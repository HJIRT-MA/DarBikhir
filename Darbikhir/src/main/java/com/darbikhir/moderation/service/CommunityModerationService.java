package com.darbikhir.moderation.service;

import com.darbikhir.common.exception.BadRequestException;
import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.common.text.PlainText;
import com.darbikhir.community.dto.BanResponse;
import com.darbikhir.community.entity.Comment;
import com.darbikhir.community.entity.CommunityBan;
import com.darbikhir.community.entity.CommunityRole;
import com.darbikhir.community.entity.Post;
import com.darbikhir.community.repository.CommentRepository;
import com.darbikhir.community.repository.CommunityBanRepository;
import com.darbikhir.community.repository.CommunityMemberRepository;
import com.darbikhir.community.repository.PostRepository;
import com.darbikhir.community.service.CommunityAccess;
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

/** What the moderators of a community do in it. Every method checks their role first. */
@Service
public class CommunityModerationService {

    private static final Logger log = LoggerFactory.getLogger(CommunityModerationService.class);
    private static final int MAX_PINNED = 3;
    private static final String RESTORED_NOTE = "Contenu rétabli par la modération de la communauté";

    private final CommunityAccess access;
    private final PostRepository postRepository;
    private final CommentRepository commentRepository;
    private final CommunityBanRepository banRepository;
    private final CommunityMemberRepository memberRepository;
    private final ReportRepository reportRepository;
    private final UserService userService;
    private final ModerationNotifier notifier;

    public CommunityModerationService(
            CommunityAccess access,
            PostRepository postRepository,
            CommentRepository commentRepository,
            CommunityBanRepository banRepository,
            CommunityMemberRepository memberRepository,
            ReportRepository reportRepository,
            UserService userService,
            ModerationNotifier notifier) {
        this.access = access;
        this.postRepository = postRepository;
        this.commentRepository = commentRepository;
        this.banRepository = banRepository;
        this.memberRepository = memberRepository;
        this.reportRepository = reportRepository;
        this.userService = userService;
        this.notifier = notifier;
    }

    // --- Posts ---

    @Transactional
    public void pin(UUID postId, boolean pinned, Jwt jwt) {
        Post post = requireVisiblePost(postId);
        String slug = post.getCommunity().getSlug();
        UUID moderatorId = access.requireModerator(slug, jwt).getId();
        if (pinned && !post.isPinned() && postRepository.countPinned(slug) >= MAX_PINNED) {
            throw new BusinessRuleException("A community cannot have more than " + MAX_PINNED + " pinned posts");
        }
        post.setPinned(pinned);
        audit(pinned ? "POST_PINNED" : "POST_UNPINNED", moderatorId, slug, postId);
    }

    @Transactional
    public void lock(UUID postId, boolean locked, Jwt jwt) {
        Post post = requireVisiblePost(postId);
        String slug = post.getCommunity().getSlug();
        UUID moderatorId = access.requireModerator(slug, jwt).getId();
        post.setLocked(locked);
        audit(locked ? "POST_LOCKED" : "POST_UNLOCKED", moderatorId, slug, postId);
    }

    // --- Removed contents: hidden from everyone but their author, who can read the reason ---

    @Transactional
    public void removePost(UUID postId, String reason, Jwt jwt) {
        Post post = requireVisiblePost(postId);
        String slug = post.getCommunity().getSlug();
        UUID moderatorId = access.requireModerator(slug, jwt).getId();
        post.hideByCommunity(PlainText.require(reason, "Reason"));
        notifier.hidden(post);
        settleReports(postId, ReportStatus.UPHELD, moderatorId, post.getHiddenReason());
        audit("COMMUNITY_POST_REMOVED", moderatorId, slug, postId);
    }

    @Transactional
    public void removeComment(UUID commentId, String reason, Jwt jwt) {
        Comment comment = commentRepository.findLocked(commentId)
                .filter(found -> found.isVisibleToEveryone() && found.getPost().isVisibleToEveryone())
                .orElseThrow(() -> new ResourceNotFoundException("Comment not found"));
        String slug = comment.getPost().getCommunity().getSlug();
        UUID moderatorId = access.requireModerator(slug, jwt).getId();
        comment.hideByCommunity(PlainText.require(reason, "Reason"));
        notifier.hidden(comment);
        settleReports(commentId, ReportStatus.UPHELD, moderatorId, comment.getHiddenReason());
        audit("COMMUNITY_COMMENT_REMOVED", moderatorId, slug, commentId);
    }

    @Transactional
    public PageResponse<HiddenContentResponse> listRemoved(
            String slug, ReportTargetType type, int page, int size, Jwt jwt) {
        access.requireModerator(slug, jwt);
        PageRequest pageable = PageRequest.of(page, size);
        return switch (type) {
            case POST -> PageResponse.from(
                    postRepository.findHiddenByCommunity(slug, pageable), HiddenContentResponse::from);
            case COMMENT -> PageResponse.from(
                    commentRepository.findHiddenByCommunity(slug, pageable), HiddenContentResponse::from);
            case LISTING -> throw noListing();
        };
    }

    /** Only what the community removed: the decisions of the administrators look missing here. */
    @Transactional
    public void restore(String slug, ReportTargetType type, UUID targetId, Jwt jwt) {
        UUID moderatorId = access.requireModerator(slug, jwt).getId();
        switch (type) {
            case POST -> {
                Post post = postRepository.findLocked(targetId)
                        .filter(found -> found.isHiddenByCommunity() && isIn(slug, found))
                        .orElseThrow(CommunityModerationService::contentNotFound);
                post.restore();
                notifier.restored(post);
            }
            case COMMENT -> {
                Comment comment = commentRepository.findLocked(targetId)
                        .filter(found -> found.isHiddenByCommunity() && !found.isErased()
                                && isIn(slug, found.getPost()))
                        .orElseThrow(CommunityModerationService::contentNotFound);
                comment.restore();
                notifier.restored(comment);
            }
            case LISTING -> throw noListing();
        }
        settleReports(targetId, ReportStatus.DISMISSED, moderatorId, RESTORED_NOTE);
        audit("COMMUNITY_CONTENT_RESTORED", moderatorId, slug, targetId);
    }

    // --- Banned members ---

    @Transactional
    public PageResponse<BanResponse> listBans(String slug, int page, int size, Jwt jwt) {
        access.requireModerator(slug, jwt);
        return PageResponse.from(banRepository.findIn(slug, PageRequest.of(page, size)), BanResponse::from);
    }

    /** The member also leaves the community. Banning again replaces the reason. */
    @Transactional
    public void ban(String slug, UUID memberId, String reason, Jwt jwt) {
        UUID moderatorId = access.requireModerator(slug, jwt).getId();
        if (memberId.equals(moderatorId)) {
            throw new BusinessRuleException("Moderators cannot ban themselves");
        }
        userService.getByIdOrThrow(memberId);
        if (memberRepository.existsByCommunitySlugAndUserIdAndRole(slug, memberId, CommunityRole.MODERATOR)) {
            throw new BusinessRuleException("A moderator cannot be banned, remove the role first");
        }
        banRepository.save(new CommunityBan(slug, memberId, PlainText.require(reason, "Reason"), moderatorId));
        memberRepository.remove(slug, memberId);
        audit("COMMUNITY_MEMBER_BANNED", moderatorId, slug, memberId);
    }

    @Transactional
    public void unban(String slug, UUID memberId, Jwt jwt) {
        UUID moderatorId = access.requireModerator(slug, jwt).getId();
        if (banRepository.remove(slug, memberId) == 1) {
            audit("COMMUNITY_MEMBER_UNBANNED", moderatorId, slug, memberId);
        }
    }

    // --- Helpers ---

    private Post requireVisiblePost(UUID postId) {
        return postRepository.findLocked(postId)
                .filter(Post::isVisibleToEveryone)
                .orElseThrow(() -> new ResourceNotFoundException("Post not found"));
    }

    private void settleReports(UUID targetId, ReportStatus status, UUID moderatorId, String note) {
        reportRepository.settle(targetId, status, moderatorId, note, Instant.now());
    }

    private static boolean isIn(String slug, Post post) {
        return post.getCommunity().getSlug().equals(slug);
    }

    private static BadRequestException noListing() {
        return new BadRequestException("A community only contains posts and comments");
    }

    private static ResourceNotFoundException contentNotFound() {
        return new ResourceNotFoundException("Content not found");
    }

    private static void audit(String event, UUID moderatorId, String slug, UUID targetId) {
        log.info("SECURITY_AUDIT event={} moderatorId={} community={} targetId={}", event, moderatorId, slug, targetId);
    }
}
