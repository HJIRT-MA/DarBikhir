package com.darbikhir.community.dto;

import com.darbikhir.community.entity.Community;
import com.darbikhir.community.entity.CommunityKind;

public record CommunityResponse(String slug, CommunityKind kind, String name, String description) {

    public static CommunityResponse from(Community community) {
        return new CommunityResponse(
                community.getSlug(), community.getKind(), community.getName(), community.getDescription());
    }
}
