package com.darbikhir.community.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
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
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;

@Service
public class CommentService {

    private final CommentRepository commentRepository;
    private final CommentVoteRepository voteRepository;
    private final PostService postService;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;

    public CommentService(
            CommentRepository commentRepository,
            CommentVoteRepository voteRepository,
            PostService postService,
            UserService userService,
            MemberRateLimiter rateLimiter) {
        this.commentRepository = commentRepository;
        this.voteRepository = voteRepository;
        this.postService = postService;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
    }

    /** One page of comments, each with all its replies from the oldest to the newest. */
    @Transactional(readOnly = true)
    public PageResponse<CommentResponse> list(UUID postId, ContributionSort sort, int page, int size, Jwt jwt) {
        UUID viewerId = userService.viewerId(jwt);
        postService.requireReadable(postId, viewerId);

        Page<Comment> threads = commentRepository.findThreads(
                postId, viewerId, PageRequest.of(page, size, sort.toSort()));
        List<UUID> threadIds = threads.map(Comment::getId).getContent();
        List<Comment> replies = threadIds.isEmpty()
                ? List.of()
                : commentRepository.findVisibleReplies(threadIds, viewerId);
        Map<UUID, Integer> votes = myVotes(
                viewerId, Stream.concat(threadIds.stream(), replies.stream().map(Comment::getId)).toList());
        Map<UUID, List<CommentResponse>> repliesByThread = replies.stream().collect(Collectors.groupingBy(
                reply -> reply.getParent().getId(),
                Collectors.mapping(
                        reply -> CommentResponse.from(reply, votes.getOrDefault(reply.getId(), 0), List.of()),
                        Collectors.toList())));

        return PageResponse.from(threads, comment -> {
            List<CommentResponse> answers = repliesByThread.getOrDefault(comment.getId(), List.of());
            return comment.isVisibleTo(viewerId)
                    ? CommentResponse.from(comment, votes.getOrDefault(comment.getId(), 0), answers)
                    : CommentResponse.removed(comment, answers);
        });
    }

    @Transactional
    public CommentResponse create(UUID postId, CommentRequest request, Jwt jwt) {
        User author = userService.requireActiveUser(jwt);
        Post post = postService.requireReadable(postId, author.getId());
        if (post.isHidden()) {
            throw new BusinessRuleException("A post hidden by a moderator cannot be commented");
        }
        Comment parent = request.parentId() == null ? null : requireParent(request.parentId(), postId);
        rateLimiter.acquire(author.getId(), MemberAction.COMMENT);
        Comment comment = commentRepository.saveAndFlush(
                new Comment(post, parent, author, request.body().trim()));
        return CommentResponse.from(comment, 0, List.of());
    }

    /** The answer has no replies: the client already shows them. */
    @Transactional
    public CommentResponse update(UUID commentId, CommentRequest request, Jwt jwt) {
        Comment comment = requireOwned(commentId, jwt);
        if (comment.isHidden()) {
            throw new BusinessRuleException("A comment hidden by a moderator cannot be edited");
        }
        comment.edit(request.body().trim());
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
        if (parent.isReply()) {
            throw new BusinessRuleException("Replies cannot be answered, answer the comment instead");
        }
        return parent;
    }

    private Comment requireOwned(UUID commentId, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return commentRepository.findLocked(commentId)
                .filter(comment -> comment.isWrittenBy(userId) && comment.isVisibleTo(userId))
                .orElseThrow(CommentService::notFound);
    }

    private Map<UUID, Integer> myVotes(UUID viewerId, List<UUID> commentIds) {
        return commentIds.isEmpty()
                ? Map.of()
                : voteRepository.findByUserIdAndCommentIdIn(viewerId, commentIds).stream()
                        .collect(Collectors.toMap(CommentVote::getCommentId, CommentVote::getDirection));
    }

    private static ResourceNotFoundException notFound() {
        return new ResourceNotFoundException("Comment not found");
    }
}
