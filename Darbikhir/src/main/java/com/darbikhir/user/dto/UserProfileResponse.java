package com.darbikhir.user.dto;

import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record UserProfileResponse(
        UUID id,
        String keycloakId,
        String fullName,
        String email,
        String phone,
        String city,
        UserStatus status,
        List<String> roles,
        Instant createdAt,
        Instant updatedAt
) {
    public static UserProfileResponse from(User user, List<String> roles) {
        return new UserProfileResponse(
                user.getId(),
                user.getKeycloakId(),
                user.getFullName(),
                user.getEmail(),
                user.getPhone(),
                user.getCity(),
                user.getStatus(),
                roles == null ? List.of() : List.copyOf(roles),
                user.getCreatedAt(),
                user.getUpdatedAt()
        );
    }
}
