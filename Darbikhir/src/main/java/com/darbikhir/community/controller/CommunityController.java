package com.darbikhir.community.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.community.dto.ContributionSort;
import com.darbikhir.community.dto.PostRequest;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.service.PostService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/communities")
@Tag(name = "Communities", description = "Fixed list of communities, and their posts")
public class CommunityController {

    private final PostService postService;

    public CommunityController(PostService postService) {
        this.postService = postService;
    }

    @GetMapping
    @Operation(summary = "List the communities (public)")
    public List<CommunityResponse> list() {
        return postService.listCommunities();
    }

    @GetMapping("/{slug}")
    @Operation(summary = "Read one community (public)")
    public CommunityResponse get(@PathVariable String slug) {
        return postService.getCommunity(slug);
    }

    @GetMapping("/{slug}/posts")
    @Operation(summary = "List the posts of a community (public)")
    public PageResponse<PostResponse> listPosts(
            @PathVariable String slug,
            @RequestParam(defaultValue = "NEWEST") ContributionSort sort,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return postService.list(slug, sort, page, size, jwt);
    }

    @PostMapping("/{slug}/posts")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Write a post")
    public PostResponse createPost(
            @PathVariable String slug, @Valid @RequestBody PostRequest request, @AuthenticationPrincipal Jwt jwt) {
        return postService.create(slug, request, jwt);
    }
}
