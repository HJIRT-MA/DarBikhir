package com.darbikhir.community.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.community.dto.ContributionSort;
import com.darbikhir.community.dto.PostRequest;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.VoteDirection;
import com.darbikhir.community.dto.VoteResponse;
import com.darbikhir.community.entity.Community;
import com.darbikhir.community.entity.Post;
import com.darbikhir.community.entity.PostVote;
import com.darbikhir.community.repository.CommentRepository;
import com.darbikhir.community.repository.CommunityRepository;
import com.darbikhir.community.repository.PostRepository;
import com.darbikhir.community.repository.PostVoteRepository;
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

@Service
public class PostService {

    private final CommunityRepository communityRepository;
    private final PostRepository postRepository;
    private final PostVoteRepository voteRepository;
    private final CommentRepository commentRepository;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;

    public PostService(
            CommunityRepository communityRepository,
            PostRepository postRepository,
            PostVoteRepository voteRepository,
            CommentRepository commentRepository,
            UserService userService,
            MemberRateLimiter rateLimiter) {
        this.communityRepository = communityRepository;
        this.postRepository = postRepository;
        this.voteRepository = voteRepository;
        this.commentRepository = commentRepository;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
    }

    // --- Public reading: the token is optional ---

    @Transactional(readOnly = true)
    public List<CommunityResponse> listCommunities() {
        return communityRepository.findAllByOrderByDisplayOrder().stream().map(CommunityResponse::from).toList();
    }

    @Transactional(readOnly = true)
    public CommunityResponse getCommunity(String slug) {
        return CommunityResponse.from(requireCommunity(slug));
    }

    @Transactional(readOnly = true)
    public PageResponse<PostResponse> list(String slug, ContributionSort sort, int page, int size, Jwt jwt) {
        requireCommunity(slug);
        UUID viewerId = userService.viewerId(jwt);
        Page<Post> posts = postRepository.findVisible(slug, viewerId, PageRequest.of(page, size, sort.toSort()));
        List<UUID> ids = posts.map(Post::getId).getContent();
        Map<UUID, Integer> votes = myVotes(viewerId, ids);
        Map<UUID, Long> comments = commentCounts(ids);
        return PageResponse.from(posts, post -> PostResponse.from(
                post, votes.getOrDefault(post.getId(), 0), comments.getOrDefault(post.getId(), 0L)));
    }

    @Transactional(readOnly = true)
    public PostResponse get(UUID postId, Jwt jwt) {
        UUID viewerId = userService.viewerId(jwt);
        return toResponse(requireReadable(postId, viewerId), viewerId);
    }

    // --- Writing ---

    @Transactional
    public PostResponse create(String slug, PostRequest request, Jwt jwt) {
        User author = userService.requireActiveUser(jwt);
        Community community = requireCommunity(slug);
        rateLimiter.acquire(author.getId(), MemberAction.POST);
        Post post = postRepository.saveAndFlush(
                new Post(community, author, request.title().trim(), request.body().trim()));
        return PostResponse.from(post, 0, 0);
    }

    @Transactional
    public PostResponse update(UUID postId, PostRequest request, Jwt jwt) {
        Post post = requireOwned(postId, jwt);
        if (post.isHidden()) {
            throw new BusinessRuleException("A post hidden by a moderator cannot be edited");
        }
        post.edit(request.title().trim(), request.body().trim());
        return toResponse(post, post.getAuthor().getId());
    }

    /** The comments, votes and reports of the post are deleted with it. */
    @Transactional
    public void delete(UUID postId, Jwt jwt) {
        postRepository.delete(requireOwned(postId, jwt));
    }

    /** @param direction null to cancel the vote */
    @Transactional
    public VoteResponse vote(UUID postId, VoteDirection direction, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        // Votes on the same post wait for each other, so the score always matches the votes.
        Post post = postRepository.findLocked(postId)
                .filter(found -> found.isVisibleTo(userId))
                .orElseThrow(PostService::notFound);
        if (post.isWrittenBy(userId)) {
            throw new BusinessRuleException("Members cannot vote for their own post");
        }
        if (direction == null) {
            voteRepository.deleteById(new PostVote.Key(userId, postId));
        } else {
            voteRepository.save(new PostVote(userId, postId, direction.value()));
        }
        voteRepository.flush();
        post.setScore(Math.toIntExact(voteRepository.score(postId)));
        return new VoteResponse(post.getScore(), direction == null ? 0 : direction.value());
    }

    // --- Access rules ---

    /** Hidden posts and posts of suspended members look missing to everyone but their author. */
    Post requireReadable(UUID postId, UUID viewerId) {
        return postRepository.findDetailed(postId)
                .filter(post -> post.isVisibleTo(viewerId))
                .orElseThrow(PostService::notFound);
    }

    private Post requireOwned(UUID postId, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return postRepository.findDetailed(postId)
                .filter(post -> post.isWrittenBy(userId))
                .orElseThrow(PostService::notFound);
    }

    private Community requireCommunity(String slug) {
        return communityRepository.findBySlug(slug)
                .orElseThrow(() -> new ResourceNotFoundException("Community not found"));
    }

    private static ResourceNotFoundException notFound() {
        return new ResourceNotFoundException("Post not found");
    }

    // --- Mapping ---

    private PostResponse toResponse(Post post, UUID viewerId) {
        List<UUID> ids = List.of(post.getId());
        return PostResponse.from(
                post,
                myVotes(viewerId, ids).getOrDefault(post.getId(), 0),
                commentCounts(ids).getOrDefault(post.getId(), 0L));
    }

    private Map<UUID, Integer> myVotes(UUID viewerId, List<UUID> postIds) {
        return postIds.isEmpty() ? Map.of() : voteRepository.findByUserIdAndPostIdIn(viewerId, postIds).stream()
                .collect(Collectors.toMap(PostVote::getPostId, PostVote::getDirection));
    }

    private Map<UUID, Long> commentCounts(List<UUID> postIds) {
        return postIds.isEmpty() ? Map.of() : commentRepository.countVisible(postIds).stream()
                .collect(Collectors.toMap(
                        CommentRepository.CommentCount::getPostId, CommentRepository.CommentCount::getTotal));
    }
}
