package com.darbikhir.user.controller;

import com.darbikhir.security.SecurityUtils;
import com.darbikhir.user.dto.PublicUserProfileResponse;
import com.darbikhir.user.dto.UpdateUserProfileRequest;
import com.darbikhir.user.dto.UserProfileResponse;
import com.darbikhir.user.service.UserService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/users")
@Tag(name = "Users", description = "Authenticated user profile and public user profiles")
public class UserController {

    private final UserService userService;

    public UserController(UserService userService) {
        this.userService = userService;
    }

    @GetMapping("/me")
    @Operation(summary = "Get or provision current authenticated user profile")
    public UserProfileResponse getCurrentUser(
            @AuthenticationPrincipal Jwt jwt,
            Authentication authentication) {
        return userService.getOrProvisionCurrentUser(jwt, SecurityUtils.extractRoleNames(authentication));
    }

    @PutMapping("/me")
    @Operation(summary = "Update current authenticated user profile")
    public UserProfileResponse updateCurrentUser(
            @AuthenticationPrincipal Jwt jwt,
            Authentication authentication,
            @Valid @RequestBody UpdateUserProfileRequest request) {
        return userService.updateCurrentUser(jwt, request, SecurityUtils.extractRoleNames(authentication));
    }

    @PostMapping("/me/roles/owner")
    @Operation(summary = "Activate the OWNER role for the current user (idempotent)")
    public UserProfileResponse becomeOwner(
            @AuthenticationPrincipal Jwt jwt,
            Authentication authentication) {
        return userService.becomeOwner(jwt, SecurityUtils.extractRoleNames(authentication));
    }

    @GetMapping("/{id}/public-profile")
    @Operation(summary = "Get public user profile by user ID")
    public PublicUserProfileResponse getPublicProfile(@PathVariable UUID id) {
        return userService.getPublicProfile(id);
    }
}
