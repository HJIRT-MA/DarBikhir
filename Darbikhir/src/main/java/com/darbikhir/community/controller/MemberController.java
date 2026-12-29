package com.darbikhir.community.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.dto.BlockedMemberResponse;
import com.darbikhir.community.dto.MemberCommentResponse;
import com.darbikhir.community.dto.MemberProfileResponse;
import com.darbikhir.community.dto.PostResponse;
import com.darbikhir.community.dto.PostSort;
import com.darbikhir.community.service.MemberService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/members")
@Tag(name = "Members", description = "Activity of the members in the communities, and blocked members")
public class MemberController {

    private final MemberService memberService;

    public MemberController(MemberService memberService) {
        this.memberService = memberService;
    }

    @GetMapping("/{id}")
    @Operation(summary = "Read the activity and the karma of a member (public)")
    public MemberProfileResponse get(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        return memberService.getProfile(id, jwt);
    }

    @GetMapping("/{id}/posts")
    @Operation(summary = "List the posts of a member (public)")
    public PageResponse<PostResponse> listPosts(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "NEWEST") PostSort sort,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return memberService.listPosts(id, sort, page, size, jwt);
    }

    @GetMapping("/{id}/comments")
    @Operation(summary = "List the comments of a member (public)")
    public PageResponse<MemberCommentResponse> listComments(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size) {
        return memberService.listComments(id, page, size);
    }

    @GetMapping("/blocked")
    @Operation(summary = "List the members that one blocked")
    public PageResponse<BlockedMemberResponse> listBlocked(
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return memberService.listBlocked(page, size, jwt);
    }

    @PutMapping("/{id}/block")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Block a member (idempotent): one no longer sees their contents, they can no longer answer")
    public void block(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        memberService.block(id, jwt);
    }

    @DeleteMapping("/{id}/block")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Unblock a member (idempotent)")
    public void unblock(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        memberService.unblock(id, jwt);
    }
}
