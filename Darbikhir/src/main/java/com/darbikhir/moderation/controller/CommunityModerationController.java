package com.darbikhir.moderation.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.community.dto.BanResponse;
import com.darbikhir.community.dto.ReasonRequest;
import com.darbikhir.moderation.dto.DecisionRequest;
import com.darbikhir.moderation.dto.DecisionResponse;
import com.darbikhir.moderation.dto.HiddenContentResponse;
import com.darbikhir.moderation.dto.ReportResponse;
import com.darbikhir.moderation.entity.ReportTargetType;
import com.darbikhir.moderation.service.CommunityModerationService;
import com.darbikhir.moderation.service.ReportService;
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

/** The role is checked by the services, for each community. */
@RestController
@RequestMapping("/api/v1")
@Tag(name = "Community moderation", description = "For the moderators of a community and the administrators")
public class CommunityModerationController {

    private final CommunityModerationService moderationService;
    private final ReportService reportService;

    public CommunityModerationController(
            CommunityModerationService moderationService, ReportService reportService) {
        this.moderationService = moderationService;
        this.reportService = reportService;
    }

    @PutMapping("/posts/{id}/pin")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Show a post first in its community (3 at most)")
    public void pin(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        moderationService.pin(id, true, jwt);
    }

    @DeleteMapping("/posts/{id}/pin")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "No longer show a post first")
    public void unpin(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        moderationService.pin(id, false, jwt);
    }

    @PutMapping("/posts/{id}/lock")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Close the comments of a post")
    public void lock(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        moderationService.lock(id, true, jwt);
    }

    @DeleteMapping("/posts/{id}/lock")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Open the comments of a post again")
    public void unlock(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        moderationService.lock(id, false, jwt);
    }

    @PutMapping("/posts/{id}/removal")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Remove a post of the community; its author can read the reason")
    public void removePost(
            @PathVariable UUID id, @Valid @RequestBody ReasonRequest request, @AuthenticationPrincipal Jwt jwt) {
        moderationService.removePost(id, request.reason(), jwt);
    }

    @PutMapping("/comments/{id}/removal")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Remove a comment; its replies stay and its author can read the reason")
    public void removeComment(
            @PathVariable UUID id, @Valid @RequestBody ReasonRequest request, @AuthenticationPrincipal Jwt jwt) {
        moderationService.removeComment(id, request.reason(), jwt);
    }

    @GetMapping("/communities/{slug}/removed/{type}")
    @Operation(summary = "List the posts or comments removed by the community, latest first")
    public PageResponse<HiddenContentResponse> listRemoved(
            @PathVariable String slug, @PathVariable ReportTargetType type,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return moderationService.listRemoved(slug, type, page, size, jwt);
    }

    @PostMapping("/communities/{slug}/removed/{type}/{id}/restore")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Show again a content removed by the community")
    public void restore(
            @PathVariable String slug, @PathVariable ReportTargetType type, @PathVariable UUID id,
            @AuthenticationPrincipal Jwt jwt) {
        moderationService.restore(slug, type, id, jwt);
    }

    @GetMapping("/communities/{slug}/reports")
    @Operation(summary = "List the open reports of the community, oldest first, without the names of the reporters")
    public PageResponse<ReportResponse> listReports(
            @PathVariable String slug,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return reportService.listOpenIn(slug, page, size, jwt);
    }

    @PostMapping("/communities/{slug}/reports/{id}/decision")
    @Operation(summary = "Dismiss a report or remove its content; fraud can only be dismissed by an administrator")
    public DecisionResponse decide(
            @PathVariable String slug, @PathVariable UUID id, @Valid @RequestBody DecisionRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return reportService.decideIn(slug, id, request, jwt);
    }

    @GetMapping("/communities/{slug}/bans")
    @Operation(summary = "List the banned members, latest first")
    public PageResponse<BanResponse> listBans(
            @PathVariable String slug,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return moderationService.listBans(slug, page, size, jwt);
    }

    @PutMapping("/communities/{slug}/bans/{userId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Ban a member: they can still read, but no longer write, vote or join")
    public void ban(
            @PathVariable String slug, @PathVariable UUID userId, @Valid @RequestBody ReasonRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        moderationService.ban(slug, userId, request.reason(), jwt);
    }

    @DeleteMapping("/communities/{slug}/bans/{userId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Cancel a ban (idempotent)")
    public void unban(@PathVariable String slug, @PathVariable UUID userId, @AuthenticationPrincipal Jwt jwt) {
        moderationService.unban(slug, userId, jwt);
    }
}
