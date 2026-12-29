package com.darbikhir.community.dto;

import com.darbikhir.community.repository.ContributionTotals;
import com.darbikhir.user.entity.User;

import java.time.Instant;
import java.util.UUID;

/**
 * Public activity of a member in the communities.
 *
 * @param karma   sum of the votes received by the visible posts and comments
 * @param blocked true when the reader blocked this member
 */
public record MemberProfileResponse(
        UUID id,
        String name,
        boolean verifiedSemsar,
        Instant memberSince,
        long karma,
        long postKarma,
        long commentKarma,
        long postCount,
        long commentCount,
        boolean blocked
) {
    public static MemberProfileResponse from(
            User user, ContributionTotals posts, ContributionTotals comments, boolean blocked) {
        return new MemberProfileResponse(user.getId(), user.getFullName(), user.isVerifiedSemsar(),
                user.getCreatedAt(), posts.getScore() + comments.getScore(), posts.getScore(), comments.getScore(),
                posts.getTotal(), comments.getTotal(), blocked);
    }
}
