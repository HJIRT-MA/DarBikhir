package com.darbikhir.moderation.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.repository.CommentRepository;
import com.darbikhir.community.repository.PostRepository;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.moderation.dto.DecisionAction;
import com.darbikhir.moderation.dto.DecisionRequest;
import com.darbikhir.moderation.dto.DecisionResponse;
import com.darbikhir.moderation.dto.ReportReceipt;
import com.darbikhir.moderation.dto.ReportRequest;
import com.darbikhir.moderation.dto.ReportResponse;
import com.darbikhir.moderation.entity.Report;
import com.darbikhir.moderation.entity.ReportStatus;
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

    private final ReportRepository reportRepository;
    private final PostRepository postRepository;
    private final CommentRepository commentRepository;
    private final ListingRepository listingRepository;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;

    public ReportService(
            ReportRepository reportRepository,
            PostRepository postRepository,
            CommentRepository commentRepository,
            ListingRepository listingRepository,
            UserService userService,
            MemberRateLimiter rateLimiter) {
        this.reportRepository = reportRepository;
        this.postRepository = postRepository;
        this.commentRepository = commentRepository;
        this.listingRepository = listingRepository;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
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
        return new ReportReceipt(report.getId());
    }

    @Transactional(readOnly = true)
    public PageResponse<ReportResponse> listOpen(int page, int size) {
        return PageResponse.from(reportRepository.findOpen(PageRequest.of(page, size)), ReportResponse::from);
    }

    /** One decision answers all the open reports about the same content. */
    @Transactional
    public DecisionResponse decide(UUID reportId, DecisionRequest request, Jwt jwt) {
        UUID moderatorId = userService.requireActiveUser(jwt).getId();
        Report report = reportRepository.findById(reportId)
                .orElseThrow(() -> new ResourceNotFoundException("Report not found"));
        boolean hide = request.action() == DecisionAction.HIDE;
        String note = request.note().trim();

        int settled = !report.isOpen() ? 0 : reportRepository.settle(
                report.getTargetId(), hide ? ReportStatus.UPHELD : ReportStatus.DISMISSED,
                moderatorId, note, Instant.now());
        if (settled == 0) {
            throw new ConflictException("This report has already been settled");
        }
        if (hide) {
            report.hideTarget(note);
        }
        log.info("SECURITY_AUDIT event={} moderatorId={} reportId={} targetType={} targetId={} settledReports={}",
                hide ? "CONTENT_HIDDEN" : "REPORT_DISMISSED",
                moderatorId, reportId, report.getTargetType(), report.getTargetId(), settled);
        return new DecisionResponse(settled);
    }

    private Optional<Report> reportOnVisibleContent(ReportRequest request, User reporter) {
        UUID reporterId = reporter.getId();
        String details = StringUtils.hasText(request.details()) ? request.details().trim() : null;
        return switch (request.targetType()) {
            case POST -> postRepository.findById(request.targetId())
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

    private static void refuseOwnContent(boolean ownContent) {
        if (ownContent) {
            throw new BusinessRuleException("Members cannot report their own content");
        }
    }
}
