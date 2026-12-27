package com.darbikhir.moderation.service;

import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.entity.Comment;
import com.darbikhir.community.entity.Post;
import com.darbikhir.community.repository.CommentRepository;
import com.darbikhir.community.repository.PostRepository;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.moderation.dto.HiddenContentResponse;
import com.darbikhir.moderation.entity.ReportStatus;
import com.darbikhir.moderation.entity.ReportTargetType;
import com.darbikhir.moderation.repository.ReportRepository;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
public class HiddenContentService {

    private static final Logger log = LoggerFactory.getLogger(HiddenContentService.class);
    private static final String RESTORED_NOTE = "Contenu rétabli par un administrateur";

    private final PostRepository postRepository;
    private final CommentRepository commentRepository;
    private final ListingRepository listingRepository;
    private final ReportRepository reportRepository;
    private final UserService userService;
    private final ModerationNotifier notifier;

    public HiddenContentService(
            PostRepository postRepository,
            CommentRepository commentRepository,
            ListingRepository listingRepository,
            ReportRepository reportRepository,
            UserService userService,
            ModerationNotifier notifier) {
        this.postRepository = postRepository;
        this.commentRepository = commentRepository;
        this.listingRepository = listingRepository;
        this.reportRepository = reportRepository;
        this.userService = userService;
        this.notifier = notifier;
    }

    @Transactional(readOnly = true)
    public PageResponse<HiddenContentResponse> list(ReportTargetType type, int page, int size) {
        PageRequest pageable = PageRequest.of(page, size);
        return switch (type) {
            case POST -> PageResponse.from(postRepository.findHidden(pageable), HiddenContentResponse::from);
            case COMMENT -> PageResponse.from(commentRepository.findHidden(pageable), HiddenContentResponse::from);
            case LISTING -> PageResponse.from(listingRepository.findHidden(pageable), HiddenContentResponse::from);
        };
    }

    /** The open reports are dismissed too, so that they do not hide the post again. */
    @Transactional
    public void restore(ReportTargetType type, UUID targetId, Jwt jwt) {
        UUID moderatorId = userService.requireActiveUser(jwt).getId();
        switch (type) {
            case POST -> {
                Post post = postRepository.findLocked(targetId).orElseThrow(HiddenContentService::notFound);
                requireHidden(post.isHidden());
                post.restore();
                notifier.restored(post);
            }
            case COMMENT -> {
                Comment comment = commentRepository.findLocked(targetId)
                        .filter(found -> !found.isErased())
                        .orElseThrow(HiddenContentService::notFound);
                requireHidden(comment.isHidden());
                comment.restore();
                notifier.restored(comment);
            }
            case LISTING -> {
                Listing listing = listingRepository.findById(targetId).orElseThrow(HiddenContentService::notFound);
                requireHidden(listing.isHidden());
                listing.restore();
                notifier.restored(listing);
            }
        }
        int settled = reportRepository.settle(
                targetId, ReportStatus.DISMISSED, moderatorId, RESTORED_NOTE, Instant.now());
        log.info("SECURITY_AUDIT event=CONTENT_RESTORED moderatorId={} targetType={} targetId={} settledReports={}",
                moderatorId, type, targetId, settled);
    }

    private static void requireHidden(boolean hidden) {
        if (!hidden) {
            throw new ConflictException("This content is not hidden");
        }
    }

    private static ResourceNotFoundException notFound() {
        return new ResourceNotFoundException("Content not found");
    }
}
