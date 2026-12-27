package com.darbikhir.community.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.dto.CommentRequest;
import com.darbikhir.community.dto.CommentResponse;
import com.darbikhir.community.dto.ContributionSort;
import com.darbikhir.community.dto.PostRequest;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.VoteRequest;
import com.darbikhir.community.dto.VoteResponse;
import com.darbikhir.community.service.CommentService;
import com.darbikhir.community.service.PostService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.http.HttpStatus;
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
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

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
