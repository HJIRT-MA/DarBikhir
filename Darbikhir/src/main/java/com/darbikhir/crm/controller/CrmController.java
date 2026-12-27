package com.darbikhir.crm.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.crm.dto.DashboardResponse;
import com.darbikhir.crm.dto.ProspectRequest;
import com.darbikhir.crm.dto.ProspectResponse;
import com.darbikhir.crm.dto.StageRequest;
import com.darbikhir.crm.entity.ProspectStage;
import com.darbikhir.crm.service.ProspectService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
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
@RequestMapping("/api/v1/crm")
@PreAuthorize("hasRole('SEMSAR')")
@Tag(name = "CRM", description = "Prospects of a semsar, visible to this semsar only")
public class CrmController {

    private final ProspectService prospectService;

    public CrmController(ProspectService prospectService) {
        this.prospectService = prospectService;
    }

    @GetMapping("/dashboard")
    @Operation(summary = "Count the prospects per stage and the published listings (SEMSAR only)")
    public DashboardResponse dashboard(@AuthenticationPrincipal Jwt jwt) {
        return prospectService.dashboard(jwt);
    }

    @GetMapping("/prospects")
    @Operation(summary = "List one's own prospects at a stage, latest change first (SEMSAR only)")
    public PageResponse<ProspectResponse> list(
            @RequestParam(defaultValue = "NEW") ProspectStage stage,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return prospectService.list(stage, page, size, jwt);
    }

    @PostMapping("/prospects")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Add a prospect at the stage NEW (SEMSAR only)")
    public ProspectResponse create(
            @Valid @RequestBody ProspectRequest request, @AuthenticationPrincipal Jwt jwt) {
        return prospectService.create(request, jwt);
    }

    @PutMapping("/prospects/{id}")
    @Operation(summary = "Update one's own prospect (SEMSAR only)")
    public ProspectResponse update(
            @PathVariable UUID id,
            @Valid @RequestBody ProspectRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return prospectService.update(id, request, jwt);
    }

    @PutMapping("/prospects/{id}/stage")
    @Operation(summary = "Move a prospect to another stage (SEMSAR only)")
    public ProspectResponse moveTo(
            @PathVariable UUID id, @Valid @RequestBody StageRequest request, @AuthenticationPrincipal Jwt jwt) {
        return prospectService.moveTo(id, request.stage(), jwt);
    }

    @DeleteMapping("/prospects/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Delete one's own prospect (SEMSAR only)")
    public void delete(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        prospectService.delete(id, jwt);
    }
}
