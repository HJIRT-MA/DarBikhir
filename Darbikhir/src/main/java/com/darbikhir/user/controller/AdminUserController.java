package com.darbikhir.user.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.security.SecurityUtils;
import com.darbikhir.user.dto.UpdateUserStatusRequest;
import com.darbikhir.user.dto.UserProfileResponse;
import com.darbikhir.user.service.UserService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/admin/users")
@PreAuthorize("hasRole('ADMIN')")
@Tag(name = "Admin - Users", description = "Administrative user management")
public class AdminUserController {

    private final UserService userService;

    public AdminUserController(UserService userService) {
        this.userService = userService;
    }

    @GetMapping
    @Operation(summary = "List all platform users (ADMIN only)")
    public PageResponse<UserProfileResponse> listUsers(
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        return userService.listUsers(pageable);
    }

    @PatchMapping("/{id}/status")
    @Operation(summary = "Suspend or reactivate a user account (ADMIN only)")
    public UserProfileResponse updateUserStatus(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody UpdateUserStatusRequest request) {
        return userService.updateUserStatus(SecurityUtils.extractSubject(jwt), id, request.status());
    }
}
