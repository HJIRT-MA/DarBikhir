package com.darbikhir.community.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.dto.CommunityMemberResponse;
import com.darbikhir.community.dto.CommunityRequest;
import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.community.dto.CommunityUpdateRequest;
import com.darbikhir.community.dto.PostRequest;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.PostSort;
import com.darbikhir.community.dto.TopPeriod;
import com.darbikhir.community.entity.PostTag;
import com.darbikhir.community.service.CommunityService;
import com.darbikhir.community.service.PostService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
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

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/communities")
@Tag(name = "Communities", description = "Communities, their members and their posts")
public class CommunityController {

    private final CommunityService communityService;
    private final PostService postService;

    public CommunityController(CommunityService communityService, PostService postService) {
        this.communityService = communityService;
        this.postService = postService;
    }

    @GetMapping
    @Operation(summary = "List or search the communities, the largest first (public)")
    public List<CommunityResponse> list(
            @RequestParam(defaultValue = "") @Size(max = 80) String q, @AuthenticationPrincipal Jwt jwt) {
        return communityService.search(q, jwt);
    }

    @GetMapping("/joined")
    @Operation(summary = "List the communities that one joined")
    public List<CommunityResponse> listJoined(@AuthenticationPrincipal Jwt jwt) {
        return communityService.listJoined(jwt);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Create a community and become its moderator; a name already used is refused")
    public CommunityResponse create(
            @Valid @RequestBody CommunityRequest request, @AuthenticationPrincipal Jwt jwt) {
        return communityService.create(request, jwt);
    }

    @GetMapping("/{slug}")
    @Operation(summary = "Read one community (public)")
    public CommunityResponse get(@PathVariable String slug, @AuthenticationPrincipal Jwt jwt) {
        return communityService.get(slug, jwt);
    }

    @PutMapping("/{slug}")
    @Operation(summary = "Change the description and the rules (moderators of the community)")
    public CommunityResponse update(
            @PathVariable String slug, @Valid @RequestBody CommunityUpdateRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return communityService.update(slug, request, jwt);
    }

    @PutMapping("/{slug}/membership")
    @Operation(summary = "Join a community (idempotent)")
    public CommunityResponse join(@PathVariable String slug, @AuthenticationPrincipal Jwt jwt) {
        return communityService.join(slug, jwt);
    }

    @DeleteMapping("/{slug}/membership")
    @Operation(summary = "Leave a community (idempotent)")
    public CommunityResponse leave(@PathVariable String slug, @AuthenticationPrincipal Jwt jwt) {
        return communityService.leave(slug, jwt);
    }

    @GetMapping("/{slug}/moderators")
    @Operation(summary = "List the moderators of a community (public)")
    public List<CommunityMemberResponse> listModerators(@PathVariable String slug) {
        return communityService.listModerators(slug);
    }

    @GetMapping("/{slug}/members")
    @Operation(summary = "List the members (moderators of the community)")
    public PageResponse<CommunityMemberResponse> listMembers(
            @PathVariable String slug,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return communityService.listMembers(slug, page, size, jwt);
    }

    @PutMapping("/{slug}/moderators/{userId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Make a member a moderator (moderators of the community)")
    public void addModerator(
            @PathVariable String slug, @PathVariable UUID userId, @AuthenticationPrincipal Jwt jwt) {
        communityService.addModerator(slug, userId, jwt);
    }

    @DeleteMapping("/{slug}/moderators/{userId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Remove a moderator (creator of the community), or give up one's own role")
    public void removeModerator(
            @PathVariable String slug, @PathVariable UUID userId, @AuthenticationPrincipal Jwt jwt) {
        communityService.removeModerator(slug, userId, jwt);
    }

    @GetMapping("/{slug}/posts")
    @Operation(summary = "List the posts of a community, the pinned ones first (public)")
    public PageResponse<PostResponse> listPosts(
            @PathVariable String slug,
            @RequestParam(required = false) PostTag tag,
            @RequestParam(defaultValue = "NEWEST") PostSort sort,
            @RequestParam(defaultValue = "ALL") TopPeriod period,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return postService.listInCommunity(slug, tag, sort, period, page, size, jwt);
    }

    @PostMapping("/{slug}/posts")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Write a post")
    public PostResponse createPost(
            @PathVariable String slug, @Valid @RequestBody PostRequest request, @AuthenticationPrincipal Jwt jwt) {
        return postService.create(slug, request, jwt);
    }
}
