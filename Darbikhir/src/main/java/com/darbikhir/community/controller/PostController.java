package com.darbikhir.community.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.dto.CommentRequest;
import com.darbikhir.community.dto.CommentResponse;
import com.darbikhir.community.dto.ContributionSort;
import com.darbikhir.community.dto.PostRequest;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.PostSort;
import com.darbikhir.community.dto.TopPeriod;
import com.darbikhir.community.dto.VoteRequest;
import com.darbikhir.community.dto.VoteResponse;
import com.darbikhir.community.entity.PostTag;
import com.darbikhir.community.service.CommentService;
import com.darbikhir.community.service.PostService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.time.Duration;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/posts")
@Tag(name = "Posts", description = "Community posts, their votes and their comments")
public class PostController {

    private final PostService postService;
    private final CommentService commentService;

    public PostController(PostService postService, CommentService commentService) {
        this.postService = postService;
        this.commentService = commentService;
    }

    @GetMapping
    @Operation(summary = "List or search the posts of every community (public)")
    public PageResponse<PostResponse> search(
            @RequestParam(defaultValue = "") @Size(max = 100) String q,
            @RequestParam(required = false) PostTag tag,
            @RequestParam(defaultValue = "HOT") PostSort sort,
            @RequestParam(defaultValue = "ALL") TopPeriod period,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return postService.search(q, tag, sort, period, page, size, jwt);
    }

    @GetMapping("/home")
    @Operation(summary = "List the posts of the communities that one joined")
    public PageResponse<PostResponse> home(
            @RequestParam(defaultValue = "HOT") PostSort sort,
            @RequestParam(defaultValue = "ALL") TopPeriod period,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return postService.home(sort, period, page, size, jwt);
    }

    @GetMapping("/saved")
    @Operation(summary = "List one's own saved posts, the last saved first")
    public PageResponse<PostResponse> listSaved(
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return postService.listSaved(page, size, jwt);
    }

    @PutMapping("/{id}/saved")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Save a post to read it later (idempotent)")
    public void save(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        postService.save(id, jwt);
    }

    @DeleteMapping("/{id}/saved")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Remove a post from the saved ones (idempotent)")
    public void unsave(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        postService.unsave(id, jwt);
    }

    @GetMapping("/{id}/images/{imageId}")
    @Operation(summary = "Download a photo; same visibility as its post")
    public ResponseEntity<Resource> getImage(
            @PathVariable UUID id, @PathVariable UUID imageId, @AuthenticationPrincipal Jwt jwt) {
        PostService.PostPhoto photo = postService.getImage(id, imageId, jwt);
        CacheControl cache = photo.publiclyVisible()
                ? CacheControl.maxAge(Duration.ofHours(1)).cachePublic()
                : CacheControl.noStore();
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(photo.contentType()))
                .cacheControl(cache)
                .body(photo.resource());
    }

    @PostMapping(path = "/{id}/images", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Add a JPEG or PNG photo to one's own post (5 MB maximum, 6 photos per post)")
    public PostResponse addImage(
            @PathVariable UUID id, @RequestPart("file") MultipartFile file, @AuthenticationPrincipal Jwt jwt)
            throws IOException {
        return postService.addImage(id, file.getBytes(), jwt);
    }

    @DeleteMapping("/{id}/images/{imageId}")
    @Operation(summary = "Remove a photo from one's own post")
    public PostResponse removeImage(
            @PathVariable UUID id, @PathVariable UUID imageId, @AuthenticationPrincipal Jwt jwt) {
        return postService.removeImage(id, imageId, jwt);
    }

    @GetMapping("/{id}")
    @Operation(summary = "Read a post (public); a hidden post is only readable by its author")
    public PostResponse get(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        return postService.get(id, jwt);
    }

    @PutMapping("/{id}")
    @Operation(summary = "Edit one's own post")
    public PostResponse update(
            @PathVariable UUID id, @Valid @RequestBody PostRequest request, @AuthenticationPrincipal Jwt jwt) {
        return postService.update(id, request, jwt);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Delete one's own post, with its comments")
    public void delete(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        postService.delete(id, jwt);
    }

    @PutMapping("/{id}/vote")
    @Operation(summary = "Vote for or against a post; replaces the previous vote")
    public VoteResponse vote(
            @PathVariable UUID id, @Valid @RequestBody VoteRequest request, @AuthenticationPrincipal Jwt jwt) {
        return postService.vote(id, request.direction(), jwt);
    }

    @DeleteMapping("/{id}/vote")
    @Operation(summary = "Cancel one's own vote (idempotent)")
    public VoteResponse cancelVote(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        return postService.vote(id, null, jwt);
    }

    @GetMapping("/{id}/comments")
    @Operation(summary = "List the comments of a post with their replies (public)")
    public PageResponse<CommentResponse> listComments(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "NEWEST") ContributionSort sort,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return commentService.list(id, sort, page, size, jwt);
    }

    @PostMapping("/{id}/comments")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Comment a post, or answer a comment")
    public CommentResponse createComment(
            @PathVariable UUID id, @Valid @RequestBody CommentRequest request, @AuthenticationPrincipal Jwt jwt) {
        return commentService.create(id, request, jwt);
    }
}
