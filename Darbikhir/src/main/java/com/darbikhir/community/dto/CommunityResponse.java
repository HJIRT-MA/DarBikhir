package com.darbikhir.community.dto;

import com.darbikhir.community.entity.Community;
import com.darbikhir.community.entity.CommunityKind;

/**
 * @param joined    true when the reader is a member
 * @param moderator true when the reader can moderate it: a moderator of the community or an administrator
 * @param banned    true when the reader can no longer take part in it
 */
public record CommunityResponse(
        String slug,
        CommunityKind kind,
        String name,
        String description,
        String rules,
        long memberCount,
        boolean joined,
        boolean moderator,
        boolean banned
) {
    public static CommunityResponse from(
            Community community, long memberCount, boolean joined, boolean moderator, boolean banned) {
        return new CommunityResponse(community.getSlug(), community.getKind(), community.getName(),
                community.getDescription(), community.getRules(), memberCount, joined, moderator, banned);
    }
}
