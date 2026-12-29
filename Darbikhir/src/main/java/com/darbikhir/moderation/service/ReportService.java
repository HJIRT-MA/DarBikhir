package com.darbikhir.moderation.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.entity.Post;
import com.darbikhir.community.repository.CommentRepository;
import com.darbikhir.community.repository.PostRepository;
import com.darbikhir.community.service.CommunityAccess;
import com.darbikhir.config.AppProperties;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.moderation.dto.DecisionAction;
import com.darbikhir.moderation.dto.DecisionRequest;
import com.darbikhir.moderation.dto.DecisionResponse;
import com.darbikhir.moderation.dto.ReportReceipt;
import com.darbikhir.moderation.dto.ReportRequest;
import com.darbikhir.moderation.dto.ReportResponse;
import com.darbikhir.moderation.entity.Report;
import com.darbikhir.moderation.entity.ReportStatus;
import com.darbikhir.moderation.entity.ReportTargetType;
import com.darbikhir.moderation.repository.ReportRepository;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

@Service
public class ReportService {

    private static final Logger log = LoggerFactory.getLogger(ReportService.class);

    /** Shown to the author until an administrator decides. */
    private static final String AUTOMATIC_REASON =
            "nombreux signalements, en attente de vérification par un administrateur";

    private final ReportRepository reportRepository;
    private final CommunityAccess access;
    private final PostRepository postRepository;
    private final CommentRepository commentRepository;
    private final ListingRepository listingRepository;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;
    private final ModerationNotifier notifier;
    private final int reportsBeforeHiding;

    public ReportService(
            ReportRepository reportRepository,
            CommunityAccess access,
            PostRepository postRepository,
            CommentRepository commentRepository,
            ListingRepository listingRepository,
            UserService userService,
            MemberRateLimiter rateLimiter,
            ModerationNotifier notifier,
            AppProperties properties) {
        this.reportRepository = reportRepository;
        this.access = access;
        this.postRepository = postRepository;
        this.commentRepository = commentRepository;
        this.listingRepository = listingRepository;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
        this.notifier = notifier;
        this.reportsBeforeHiding = properties.getLimits().getReportsBeforeHiding();
    }

    @Transactional
    public ReportReceipt create(ReportRequest request, Jwt jwt) {
        User reporter = userService.requireActiveUser(jwt);
        Report report = reportOnVisibleContent(request, reporter)
                .orElseThrow(() -> new ResourceNotFoundException("Content not found"));
        if (reportRepository.existsByOpenKey(Report.openKey(request.targetId(), reporter.getId()))) {
            throw new ConflictException("You have already reported this content");
        }
        rateLimiter.acquire(reporter.getId(), MemberAction.REPORT);
        // If the same report arrives twice at once, the unique open_key refuses the second one (409).
        reportRepository.saveAndFlush(report);
        log.info("SECURITY_AUDIT event=CONTENT_REPORTED reportId={} userId={} targetType={} targetId={}",
                report.getId(), reporter.getId(), report.getTargetType(), report.getTargetId());
        if (report.getPost() != null) {
            hideIfReportedTooOften(report.getPost());
        }
        return new ReportReceipt(report.getId());
    }

    @Transactional(readOnly = true)
    public PageResponse<ReportResponse> listOpen(int page, int size) {
        return PageResponse.from(reportRepository.findOpen(PageRequest.of(page, size)), ReportResponse::from);
    }

    /**
     * One decision answers all the open reports about the same content.
     * Dismissing them also shows again a post that was hidden automatically.
     */
    @Transactional
    public DecisionResponse decide(UUID reportId, DecisionRequest request, Jwt jwt) {
        UUID moderatorId = userService.requireActiveUser(jwt).getId();
        Report report = reportRepository.findById(reportId).orElseThrow(ReportService::reportNotFound);
        return decide(report, request, moderatorId, false);
    }

    // --- Moderators of a community ---

    @Transactional
    public PageResponse<ReportResponse> listOpenIn(String slug, int page, int size, Jwt jwt) {
        access.requireModerator(slug, jwt);
        return PageResponse.from(
                reportRepository.findOpenIn(slug, PageRequest.of(page, size)), ReportResponse::anonymous);
    }

    /**
     * Anyone can create a community, so its moderators cannot close the reports about themselves,
     * nor make a fraud report disappear before an administrator reads it.
     */
    @Transactional
    public DecisionResponse decideIn(String slug, UUID reportId, DecisionRequest request, Jwt jwt) {
        UUID moderatorId = access.requireModerator(slug, jwt).getId();
        Report report = reportRepository.findById(reportId)
                .filter(found -> slug.equals(found.getCommunitySlug()))
                .orElseThrow(ReportService::reportNotFound);
        if (report.isTargetWrittenBy(moderatorId)) {
            throw new BusinessRuleException("Moderators cannot judge their own content");
        }
        if (report.isOpen() && report.isTargetHidden()) {
            throw new BusinessRuleException("An administrator must decide about this content");
        }
        if (request.action() == DecisionAction.DISMISS && reportRepository.isReportedAsFraud(report.getTargetId())) {
            throw new BusinessRuleException("Only an administrator can dismiss a fraud report");
        }
        return decide(report, request, moderatorId, true);
    }

    private DecisionResponse decide(
            Report report, DecisionRequest request, UUID moderatorId, boolean byCommunity) {
        boolean hide = request.action() == DecisionAction.HIDE;
        String note = request.note().trim();
        if (report.getTargetType() == ReportTargetType.POST) {
            // No new report is counted while the open ones are being settled.
            postRepository.findLocked(report.getTargetId());
        }

        int settled = !report.isOpen() ? 0 : reportRepository.settle(
                report.getTargetId(), hide ? ReportStatus.UPHELD : ReportStatus.DISMISSED,
                moderatorId, note, Instant.now());
        if (settled == 0) {
            throw new ConflictException("This report has already been settled");
        }
        if (hide) {
            if (byCommunity) {
                report.hideTargetByCommunity(note);
            } else {
                report.hideTarget(note);
            }
            notifier.targetHidden(report);
        } else if (report.isTargetHiddenAutomatically()) {
            report.getPost().restore();
            notifier.restored(report.getPost());
        }
        log.info("SECURITY_AUDIT event={} moderatorId={} reportId={} targetType={} targetId={} settledReports={}",
                hide ? "CONTENT_HIDDEN" : "REPORT_DISMISSED",
                moderatorId, report.getId(), report.getTargetType(), report.getTargetId(), settled);
        return new DecisionResponse(settled);
    }

    /** The reports stay open: an administrator still has to confirm or cancel. */
    private void hideIfReportedTooOften(Post post) {
        long reports = reportRepository.countOpenOnPost(post.getId());
        if (reports >= reportsBeforeHiding) {
            post.hideAutomatically(AUTOMATIC_REASON);
            notifier.hidden(post);
            log.info("SECURITY_AUDIT event=CONTENT_HIDDEN_AUTOMATICALLY targetType=POST targetId={} openReports={}",
                    post.getId(), reports);
        }
    }

    private Optional<Report> reportOnVisibleContent(ReportRequest request, User reporter) {
        UUID reporterId = reporter.getId();
        String details = StringUtils.hasText(request.details()) ? request.details().trim() : null;
        return switch (request.targetType()) {
            // Reports on the same post wait for each other, so none is missed when they are counted.
            case POST -> postRepository.findLocked(request.targetId())
                    .filter(post -> post.isVisibleTo(reporterId))
                    .map(post -> {
                        refuseOwnContent(post.isWrittenBy(reporterId));
                        return Report.ofPost(post, reporter, request.reason(), details);
                    });
            case COMMENT -> commentRepository.findById(request.targetId())
                    .filter(comment -> comment.isVisibleTo(reporterId) && comment.getPost().isVisibleTo(reporterId))
                    .map(comment -> {
                        refuseOwnContent(comment.isWrittenBy(reporterId));
                        return Report.ofComment(comment, reporter, request.reason(), details);
                    });
            case LISTING -> listingRepository.findWithOwnerById(request.targetId())
                    .filter(listing -> listing.isVisibleTo(reporterId))
                    .map(listing -> {
                        refuseOwnContent(listing.isOwnedBy(reporterId));
                        return Report.ofListing(listing, reporter, request.reason(), details);
                    });
        };
    }

    private static ResourceNotFoundException reportNotFound() {
        return new ResourceNotFoundException("Report not found");
    }

    private static void refuseOwnContent(boolean ownContent) {
        if (ownContent) {
            throw new BusinessRuleException("Members cannot report their own content");
        }
    }
}
