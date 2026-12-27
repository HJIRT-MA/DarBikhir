package com.darbikhir.moderation.controller;

import com.darbikhir.moderation.dto.ReportReceipt;
import com.darbikhir.moderation.dto.ReportRequest;
import com.darbikhir.moderation.service.ReportService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/reports")
@Tag(name = "Reports", description = "Report a post, a comment or a listing to the moderators")
public class ReportController {

    private final ReportService reportService;

    public ReportController(ReportService reportService) {
        this.reportService = reportService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Report a content; one open report per member and content")
    public ReportReceipt create(@Valid @RequestBody ReportRequest request, @AuthenticationPrincipal Jwt jwt) {
        return reportService.create(request, jwt);
    }
}
