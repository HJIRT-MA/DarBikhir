package com.darbikhir.moderation.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.moderation.dto.HiddenContentResponse;
import com.darbikhir.moderation.entity.ReportTargetType;
import com.darbikhir.moderation.service.HiddenContentService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/admin/hidden-contents")
@PreAuthorize("hasRole('ADMIN')")
@Tag(name = "Admin - Hidden contents", description = "Review and restore hidden contents")
public class AdminHiddenContentController {

    private final HiddenContentService hiddenContentService;

    public AdminHiddenContentController(HiddenContentService hiddenContentService) {
        this.hiddenContentService = hiddenContentService;
    }

    @GetMapping("/{type}")
    @Operation(summary = "List the hidden contents of one type, latest first (ADMIN only)")
    public PageResponse<HiddenContentResponse> list(
            @PathVariable ReportTargetType type,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size) {
        return hiddenContentService.list(type, page, size);
    }

    @PostMapping("/{type}/{id}/restore")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Make a hidden content visible again; dismisses its open reports (ADMIN only)")
    public void restore(
            @PathVariable ReportTargetType type, @PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        hiddenContentService.restore(type, id, jwt);
    }
}
