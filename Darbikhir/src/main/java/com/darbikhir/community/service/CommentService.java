package com.darbikhir.community.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.common.text.PlainText;
import com.darbikhir.community.dto.CommentRequest;
import com.darbikhir.community.dto.CommentResponse;
import com.darbikhir.community.dto.ContributionSort;
import com.darbikhir.community.dto.VoteDirection;
import com.darbikhir.community.dto.VoteResponse;
import com.darbikhir.community.entity.Comment;
import com.darbikhir.community.entity.CommentVote;
import com.darbikhir.community.entity.Post;
import com.darbikhir.community.repository.CommentRepository;
import com.darbikhir.community.repository.CommentVoteRepository;
import com.darbikhir.community.repository.UserBlockRepository;
import com.darbikhir.notification.entity.NotificationType;
import com.darbikhir.notification.service.NotificationService;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;

@Service
public class CommentService {

    /** Deeper answers would no longer fit on a phone. */
    private static final int MAX_DEPTH = 10;

    private final CommentRepository commentRepository;
    private final CommentVoteRepository voteRepository;
    private final UserBlockRepository blockRepository;
    private final PostService postService;
    private final CommunityAccess access;
    private final UserService userService;
    private final NotificationService notificationService;
    private final MemberRateLimiter rateLimiter;

    public CommentService(
            CommentRepository commentRepository,
            CommentVoteRepository voteRepository,
            UserBlockRepository blockRepository,
            PostService postService,
            CommunityAccess access,
            UserService userService,
            NotificationService notificationService,
            MemberRateLimiter rateLimiter) {
        this.commentRepository = commentRepository;
        this.voteRepository = voteRepository;
        this.blockRepository = blockRepository;
        this.postService = postService;
        this.access = access;
        this.userService = userService;
        this.notificationService = notificationService;
        this.rateLimiter = rateLimiter;
    }

    /** One page of comments, each with all its replies: the oldest first, or the best first in the TOP order. */
    @Transactional(readOnly = true)
    public PageResponse<CommentResponse> list(UUID postId, ContributionSort sort, int page, int size, Jwt jwt) {
        UUID viewerId = userService.viewerId(jwt);
        postService.requireReadable(postId, viewerId);
        Page<Comment> threads = commentRepository.findThreads(
                postId, viewerId, PageRequest.of(page, size, sort.toSort()));
        List<UUID> threadIds = threads.map(Comment::getId).getContent();
        List<Comment> replies = commentRepository.findReplies(threadIds);
        List<UUID> ids = Stream.concat(threadIds.stream(), replies.stream().map(Comment::getId)).toList();
        Map<UUID, Integer> votes = voteRepository.findByUserIdAndCommentIdIn(viewerId, ids).stream()
                .collect(Collectors.toMap(CommentVote::getCommentId, CommentVote::getDirection));
        Stream<Comment> ordered = sort == ContributionSort.TOP
                ? replies.stream().sorted(Comparator.comparingInt(Comment::getScore).reversed())
                : replies.stream();
        CommentTree tree = new CommentTree(
                ordered.collect(Collectors.groupingBy(reply -> reply.getParent().getId())),
                votes, blockRepository.findBlockedIds(viewerId), viewerId);
        // The query only returns threads with something to show.
        return PageResponse.from(threads, thread -> tree.show(thread)
                .orElseGet(() -> CommentResponse.removed(thread, List.of())));
    }

    @Transactional
    public CommentResponse create(UUID postId, CommentRequest request, Jwt jwt) {
        User author = userService.requireActiveUser(jwt);
        Post post = postService.requireReadable(postId, author.getId());
        if (post.isHidden()) {
            throw new BusinessRuleException("A post hidden by a moderator cannot be commented");
        }
        if (post.isLocked()) {
            throw new BusinessRuleException("The moderators closed the comments of this post");
        }
        access.requireNotBanned(post.getCommunity().getSlug(), author.getId());
        Comment parent = request.parentId() == null ? null : requireParent(request.parentId(), postId);
        User answered = parent == null ? post.getAuthor() : parent.getAuthor();
        if (hasBlocked(post.getAuthor(), author) || hasBlocked(answered, author)) {
            throw new BusinessRuleException("You cannot answer this member");
        }
        String body = PlainText.require(request.body(), "Text");
        rateLimiter.acquire(author.getId(), MemberAction.COMMENT);
        Comment comment = commentRepository.saveAndFlush(new Comment(post, parent, author, body));
        if (!answered.getId().equals(author.getId())) {
            notificationService.notifyReply(
                    parent == null ? NotificationType.POST_REPLY : NotificationType.COMMENT_REPLY,
                    answered, author, postId);
        }
        return CommentResponse.from(comment, 0, List.of());
    }

    /** The answer has no replies: the client already shows them. */
    @Transactional
    public CommentResponse update(UUID commentId, CommentRequest request, Jwt jwt) {
        Comment comment = requireOwned(commentId, jwt);
        if (comment.isHidden()) {
            throw new BusinessRuleException("A comment hidden by a moderator cannot be edited");
        }
        access.requireNotBanned(comment.getPost().getCommunity().getSlug(), comment.getAuthor().getId());
        comment.edit(PlainText.require(request.body(), "Text"));
        return CommentResponse.from(comment, 0, List.of());
    }

    /** With replies, only the text is erased: the answers of the other members stay. */
    @Transactional
    public void delete(UUID commentId, Jwt jwt) {
        Comment comment = requireOwned(commentId, jwt);
        if (commentRepository.existsByParentId(commentId)) {
            comment.erase();
        } else {
            commentRepository.delete(comment);
        }
    }

    /** @param direction null to cancel the vote */
    @Transactional
    public VoteResponse vote(UUID commentId, VoteDirection direction, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        // Votes on the same comment wait for each other, so the score always matches the votes.
        Comment comment = commentRepository.findLocked(commentId)
                .filter(found -> found.isVisibleTo(userId) && found.getPost().isVisibleTo(userId))
                .orElseThrow(CommentService::notFound);
        if (comment.isWrittenBy(userId)) {
            throw new BusinessRuleException("Members cannot vote for their own comment");
        }
        access.requireNotBanned(comment.getPost().getCommunity().getSlug(), userId);
        rateLimiter.acquire(userId, MemberAction.VOTE);
        if (direction == null) {
            voteRepository.deleteById(new CommentVote.Key(userId, commentId));
        } else {
            voteRepository.save(new CommentVote(userId, commentId, direction.value()));
        }
        voteRepository.flush();
        comment.setScore(Math.toIntExact(voteRepository.score(commentId)));
        return new VoteResponse(comment.getScore(), direction == null ? 0 : direction.value());
    }

    /** Locked, so that the parent cannot be deleted while the reply is being written. */
    private Comment requireParent(UUID parentId, UUID postId) {
        Comment parent = commentRepository.findLocked(parentId)
                .filter(found -> found.getPost().getId().equals(postId) && found.isVisibleToEveryone())
                .orElseThrow(CommentService::notFound);
        if (parent.getDepth() >= MAX_DEPTH) {
            throw new BusinessRuleException("This discussion is too deep, answer a comment above");
        }
        return parent;
    }

    private Comment requireOwned(UUID commentId, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return commentRepository.findLocked(commentId)
                .filter(comment -> comment.isWrittenBy(userId) && comment.isVisibleTo(userId))
                .orElseThrow(CommentService::notFound);
    }

    private boolean hasBlocked(User member, User author) {
        return blockRepository.existsByBlockerIdAndBlockedId(member.getId(), author.getId());
    }

    private static ResourceNotFoundException notFound() {
        return new ResourceNotFoundException("Comment not found");
    }
}
