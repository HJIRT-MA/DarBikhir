package com.darbikhir.community.dto;

import com.darbikhir.community.entity.CommunityMember;
import com.darbikhir.community.entity.CommunityRole;

import java.time.Instant;
import java.util.UUID;

public record CommunityMemberResponse(UUID userId, String name, CommunityRole role, Instant joinedAt) {

    public static CommunityMemberResponse from(CommunityMember member) {
        return new CommunityMemberResponse(member.getUser().getId(), member.getUser().getFullName(),
                member.getRole(), member.getJoinedAt());
    }
}
