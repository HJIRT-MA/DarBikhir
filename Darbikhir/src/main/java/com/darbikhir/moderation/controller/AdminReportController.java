package com.darbikhir.moderation.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.moderation.dto.DecisionRequest;
import com.darbikhir.moderation.dto.DecisionResponse;
import com.darbikhir.moderation.dto.ReportResponse;
import com.darbikhir.moderation.service.ReportService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/admin/reports")
@PreAuthorize("hasRole('ADMIN')")
@Tag(name = "Admin - Reports", description = "Moderation queue")
public class AdminReportController {

    private final ReportService reportService;

    public AdminReportController(ReportService reportService) {
        this.reportService = reportService;
    }

    @GetMapping
    @Operation(summary = "List the open reports, oldest first (ADMIN only)")
    public PageResponse<ReportResponse> listOpen(
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size) {
        return reportService.listOpen(page, size);
    }

    @PostMapping("/{id}/decision")
    @Operation(summary = "Dismiss a report or hide its content; settles every open report about it (ADMIN only)")
    public DecisionResponse decide(
            @PathVariable UUID id,
            @Valid @RequestBody DecisionRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return reportService.decide(id, request, jwt);
    }
}
