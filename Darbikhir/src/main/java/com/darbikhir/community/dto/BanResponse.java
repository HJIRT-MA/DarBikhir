package com.darbikhir.community.dto;

import com.darbikhir.community.entity.CommunityBan;

import java.time.Instant;
import java.util.UUID;

public record BanResponse(UUID userId, String name, String reason, Instant createdAt) {

    public static BanResponse from(CommunityBan ban) {
        return new BanResponse(ban.getUser().getId(), ban.getUser().getFullName(), ban.getReason(),
                ban.getCreatedAt());
    }
}
