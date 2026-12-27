package com.darbikhir.verification.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.verification.dto.AdminApplicationResponse;
import com.darbikhir.verification.dto.ApplicationDecisionRequest;
import com.darbikhir.verification.dto.RevocationRequest;
import com.darbikhir.verification.entity.ApplicationStatus;
import com.darbikhir.verification.service.SemsarDecisionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.core.io.Resource;
import org.springframework.http.ResponseEntity;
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
@RequestMapping("/api/v1/admin/semsar-applications")
@PreAuthorize("hasRole('ADMIN')")
@Tag(name = "Admin - Semsar applications", description = "Verification of the semsars")
public class AdminSemsarApplicationController {

    private final SemsarDecisionService decisionService;

    public AdminSemsarApplicationController(SemsarDecisionService decisionService) {
        this.decisionService = decisionService;
    }

    @GetMapping
    @Operation(summary = "List the applications with a status, oldest first (ADMIN only)")
    public PageResponse<AdminApplicationResponse> list(
            @RequestParam(defaultValue = "PENDING") ApplicationStatus status,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size) {
        return decisionService.list(status, page, size);
    }

    @GetMapping("/{id}/documents/{documentId}")
    @Operation(summary = "Read a document; each reading is audited (ADMIN only)")
    public ResponseEntity<Resource> readDocument(
            @PathVariable UUID id, @PathVariable UUID documentId, @AuthenticationPrincipal Jwt jwt) {
        return DocumentDownload.of(decisionService.readDocument(id, documentId, jwt));
    }

    @PostMapping("/{id}/decision")
    @Operation(summary = "Approve, or refuse with a reason (ADMIN only)")
    public AdminApplicationResponse decide(
            @PathVariable UUID id,
            @Valid @RequestBody ApplicationDecisionRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return decisionService.decide(id, request, jwt);
    }

    @PostMapping("/{id}/revocation")
    @Operation(summary = "Withdraw an approval, with a reason (ADMIN only)")
    public AdminApplicationResponse revoke(
            @PathVariable UUID id,
            @Valid @RequestBody RevocationRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return decisionService.revoke(id, request, jwt);
    }
}
