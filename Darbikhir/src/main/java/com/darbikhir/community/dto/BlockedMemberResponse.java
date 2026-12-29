package com.darbikhir.community.dto;

import com.darbikhir.user.entity.User;

import java.util.UUID;

public record BlockedMemberResponse(UUID id, String name) {

    public static BlockedMemberResponse from(User user) {
        return new BlockedMemberResponse(user.getId(), user.getFullName());
    }
}
