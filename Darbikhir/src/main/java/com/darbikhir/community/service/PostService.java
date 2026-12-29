package com.darbikhir.community.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.common.storage.FileStorageService;
import com.darbikhir.common.storage.PhotoProcessor;
import com.darbikhir.common.text.PlainText;
import com.darbikhir.community.dto.PostRequest;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.PostSort;
import com.darbikhir.community.dto.TopPeriod;
import com.darbikhir.community.dto.VoteDirection;
import com.darbikhir.community.dto.VoteResponse;
import com.darbikhir.community.entity.Community;
import com.darbikhir.community.entity.Post;
import com.darbikhir.community.entity.PostImage;
import com.darbikhir.community.entity.PostTag;
import com.darbikhir.community.entity.PostVote;
import com.darbikhir.community.repository.CommentRepository;
import com.darbikhir.community.repository.PostRepository;
import com.darbikhir.community.repository.PostSpecifications;
import com.darbikhir.community.repository.PostVoteRepository;
import com.darbikhir.community.repository.SavedPostRepository;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.springframework.core.io.Resource;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
public class PostService {

    private static final int MAX_IMAGES = 6;
    private static final String IMAGE_FOLDER = "posts";

    private final PostRepository postRepository;
    private final PostVoteRepository voteRepository;
    private final SavedPostRepository savedPostRepository;
    private final CommentRepository commentRepository;
    private final ListingRepository listingRepository;
    private final CommunityAccess access;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;
    private final PhotoProcessor photoProcessor;
    private final FileStorageService fileStorage;

    public PostService(
            PostRepository postRepository,
            PostVoteRepository voteRepository,
            SavedPostRepository savedPostRepository,
            CommentRepository commentRepository,
            ListingRepository listingRepository,
            CommunityAccess access,
            UserService userService,
            MemberRateLimiter rateLimiter,
            PhotoProcessor photoProcessor,
            FileStorageService fileStorage) {
        this.postRepository = postRepository;
        this.voteRepository = voteRepository;
        this.savedPostRepository = savedPostRepository;
        this.commentRepository = commentRepository;
        this.listingRepository = listingRepository;
        this.access = access;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
        this.photoProcessor = photoProcessor;
        this.fileStorage = fileStorage;
    }

    // --- Public reading: the token is optional ---

    /** The pinned posts come first. */
    @Transactional(readOnly = true)
    public PageResponse<PostResponse> listInCommunity(
            String slug, PostTag tag, PostSort sort, TopPeriod period, int page, int size, Jwt jwt) {
        access.requireCommunity(slug);
        UUID viewerId = userService.viewerId(jwt);
        return find(PostSpecifications.inCommunity(slug).and(PostSpecifications.tagged(tag)), sort, period,
                PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "pinned").and(sort.toSort())), viewerId);
    }

    /** Posts of every community, narrowed by a text when there is one. */
    @Transactional(readOnly = true)
    public PageResponse<PostResponse> search(
            String text, PostTag tag, PostSort sort, TopPeriod period, int page, int size, Jwt jwt) {
        return find(PostSpecifications.matching(text).and(PostSpecifications.tagged(tag)), sort, period,
                PageRequest.of(page, size, sort.toSort()), userService.viewerId(jwt));
    }

    @Transactional(readOnly = true)
    public PageResponse<PostResponse> listWrittenBy(UUID authorId, PostSort sort, int page, int size, Jwt jwt) {
        return find(PostSpecifications.writtenBy(authorId), sort, TopPeriod.ALL,
                PageRequest.of(page, size, sort.toSort()), userService.viewerId(jwt));
    }

    @Transactional(readOnly = true)
    public PostResponse get(UUID postId, Jwt jwt) {
        UUID viewerId = userService.viewerId(jwt);
        return toResponse(requireReadable(postId, viewerId), viewerId);
    }

    /** @param publiclyVisible false when the photo must not be kept by a shared cache */
    public record PostPhoto(Resource resource, String contentType, boolean publiclyVisible) {
    }

    @Transactional(readOnly = true)
    public PostPhoto getImage(UUID postId, UUID imageId, Jwt jwt) {
        Post post = requireReadable(postId, userService.viewerId(jwt));
        PostImage image = requireImage(post, imageId);
        return new PostPhoto(
                fileStorage.load(image.getStorageKey()), image.getContentType(), post.isVisibleToEveryone());
    }

    // --- Personal lists ---

    /** Posts of the communities that the member joined. */
    @Transactional
    public PageResponse<PostResponse> home(PostSort sort, TopPeriod period, int page, int size, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return find(PostSpecifications.inCommunitiesOf(userId), sort, period,
                PageRequest.of(page, size, sort.toSort()), userId);
    }

    @Transactional
    public PageResponse<PostResponse> listSaved(int page, int size, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return toPageResponse(savedPostRepository.findReadable(userId, PageRequest.of(page, size)), userId);
    }

    @Transactional
    public void save(UUID postId, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        requireReadable(postId, userId);
        savedPostRepository.insertIfAbsent(userId, postId, Instant.now());
    }

    @Transactional
    public void unsave(UUID postId, Jwt jwt) {
        savedPostRepository.remove(userService.requireActiveUser(jwt).getId(), postId);
    }

    // --- Writing ---

    @Transactional
    public PostResponse create(String slug, PostRequest request, Jwt jwt) {
        User author = userService.requireActiveUser(jwt);
        Community community = access.requireCommunity(slug);
        access.requireNotBanned(slug, author.getId());
        Post post = new Post(community, author,
                PlainText.require(PlainText.cleanLine(request.title()), "Title"),
                PlainText.require(request.body(), "Text"));
        post.attach(request.tag(), PlainText.cleanLink(request.linkUrl()), attachedListing(request, null));
        rateLimiter.acquire(author.getId(), MemberAction.POST);
        return toResponse(postRepository.saveAndFlush(post), author.getId());
    }

    @Transactional
    public PostResponse update(UUID postId, PostRequest request, Jwt jwt) {
        Post post = requireEditable(postId, jwt);
        post.edit(PlainText.require(PlainText.cleanLine(request.title()), "Title"),
                PlainText.require(request.body(), "Text"));
        post.attach(request.tag(), PlainText.cleanLink(request.linkUrl()),
                attachedListing(request, post.getListing()));
        return toResponse(post, post.getAuthor().getId());
    }

    /** The comments, votes and reports of the post are deleted with it. */
    @Transactional
    public void delete(UUID postId, Jwt jwt) {
        Post post = requireOwned(postId, jwt);
        post.getImages().forEach(image -> fileStorage.delete(image.getStorageKey()));
        postRepository.delete(post);
    }

    @Transactional
    public PostResponse addImage(UUID postId, byte[] upload, Jwt jwt) {
        Post post = requireEditable(postId, jwt);
        if (post.getImages().size() >= MAX_IMAGES) {
            throw new BusinessRuleException("A post cannot have more than " + MAX_IMAGES + " photos");
        }
        rateLimiter.acquire(post.getAuthor().getId(), MemberAction.POST_IMAGE);
        byte[] photo = photoProcessor.toCleanJpeg(upload);
        String storageKey = fileStorage.store(photo, IMAGE_FOLDER, PhotoProcessor.EXTENSION);
        post.addImage(storageKey, PhotoProcessor.CONTENT_TYPE, photo.length);
        return toResponse(postRepository.saveAndFlush(post), post.getAuthor().getId());
    }

    @Transactional
    public PostResponse removeImage(UUID postId, UUID imageId, Jwt jwt) {
        Post post = requireEditable(postId, jwt);
        PostImage image = requireImage(post, imageId);
        post.removeImage(image);
        fileStorage.delete(image.getStorageKey());
        return toResponse(postRepository.saveAndFlush(post), post.getAuthor().getId());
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
        access.requireNotBanned(post.getCommunity().getSlug(), userId);
        rateLimiter.acquire(userId, MemberAction.VOTE);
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

    private Post requireEditable(UUID postId, Jwt jwt) {
        Post post = requireOwned(postId, jwt);
        if (post.isHidden()) {
            throw new BusinessRuleException("A post hidden by a moderator cannot be edited");
        }
        access.requireNotBanned(post.getCommunity().getSlug(), post.getAuthor().getId());
        return post;
    }

    private static PostImage requireImage(Post post, UUID imageId) {
        return post.getImages().stream()
                .filter(image -> image.getId().equals(imageId))
                .findFirst()
                .orElseThrow(() -> new ResourceNotFoundException("Photo not found"));
    }

    /** A listing taken offline after it was attached does not prevent the author from editing the post. */
    private Listing attachedListing(PostRequest request, Listing current) {
        if (request.listingId() == null) {
            return null;
        }
        if (current != null && current.getId().equals(request.listingId())) {
            return current;
        }
        return listingRepository.findWithOwnerById(request.listingId())
                .filter(Listing::isVisibleToEveryone)
                .orElseThrow(() -> new ResourceNotFoundException("Listing not found"));
    }

    private static ResourceNotFoundException notFound() {
        return new ResourceNotFoundException("Post not found");
    }

    // --- Mapping ---

    private PageResponse<PostResponse> find(
            Specification<Post> filter, PostSort sort, TopPeriod period, PageRequest page, UUID viewerId) {
        Instant start = sort == PostSort.TOP ? period.start() : null;
        return toPageResponse(
                postRepository.findAll(
                        PostSpecifications.visibleTo(viewerId).and(filter).and(PostSpecifications.since(start)), page),
                viewerId);
    }

    private PageResponse<PostResponse> toPageResponse(Page<Post> posts, UUID viewerId) {
        return PageResponse.from(posts, responses(posts.getContent(), viewerId));
    }

    private PostResponse toResponse(Post post, UUID viewerId) {
        return responses(List.of(post), viewerId).apply(post);
    }

    /** Reads what the reader did with all these posts at once, instead of post by post. */
    private Function<Post, PostResponse> responses(List<Post> posts, UUID viewerId) {
        List<UUID> ids = posts.stream().map(Post::getId).toList();
        List<String> slugs = posts.stream().map(post -> post.getCommunity().getSlug()).distinct().toList();
        Map<UUID, Integer> votes = voteRepository.findByUserIdAndPostIdIn(viewerId, ids).stream()
                .collect(Collectors.toMap(PostVote::getPostId, PostVote::getDirection));
        Map<UUID, Long> comments = commentRepository.countVisible(ids).stream().collect(Collectors.toMap(
                CommentRepository.CommentCount::getPostId, CommentRepository.CommentCount::getTotal));
        Set<UUID> saved = savedPostRepository.findSavedIds(viewerId, ids);
        Set<String> moderated = access.moderatedBy(viewerId, slugs);
        return post -> PostResponse.from(
                post,
                votes.getOrDefault(post.getId(), 0),
                comments.getOrDefault(post.getId(), 0L),
                saved.contains(post.getId()),
                moderated.contains(post.getCommunity().getSlug()));
    }
}
