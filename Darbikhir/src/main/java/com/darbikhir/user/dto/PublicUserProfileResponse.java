package com.darbikhir.user.dto;

import com.darbikhir.user.entity.User;

import java.time.Instant;
import java.util.UUID;

public record PublicUserProfileResponse(
        UUID id,
        String fullName,
        String city,
        Instant createdAt
) {
    public static PublicUserProfileResponse from(User user) {
        return new PublicUserProfileResponse(
                user.getId(),
                user.getFullName(),
                user.getCity(),
                user.getCreatedAt()
        );
    }
}
