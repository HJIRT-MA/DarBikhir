package com.darbikhir.pro.controller;

import com.darbikhir.pro.dto.ProfessionalProfileRequest;
import com.darbikhir.pro.dto.ProfessionalProfileResponse;
import com.darbikhir.pro.dto.SemsarPageResponse;
import com.darbikhir.pro.service.ProfessionalProfileService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/semsars")
@Tag(name = "Semsars", description = "Professional pages. The badge says what was checked; it is not a guarantee")
public class SemsarController {

    private final ProfessionalProfileService profileService;

    public SemsarController(ProfessionalProfileService profileService) {
        this.profileService = profileService;
    }

    @GetMapping("/me")
    @PreAuthorize("hasRole('SEMSAR')")
    @Operation(summary = "Get one's own professional profile (SEMSAR only)")
    public ProfessionalProfileResponse getMine(@AuthenticationPrincipal Jwt jwt) {
        return profileService.getMine(jwt);
    }

    @PutMapping("/me")
    @PreAuthorize("hasRole('SEMSAR')")
    @Operation(summary = "Update one's own professional profile (SEMSAR only)")
    public ProfessionalProfileResponse updateMine(
            @Valid @RequestBody ProfessionalProfileRequest request, @AuthenticationPrincipal Jwt jwt) {
        return profileService.updateMine(request, jwt);
    }

    @GetMapping("/{userId}")
    @Operation(summary = "Public page of a verified semsar")
    public SemsarPageResponse getPublicPage(@PathVariable UUID userId) {
        return profileService.getPublicPage(userId);
    }
}
