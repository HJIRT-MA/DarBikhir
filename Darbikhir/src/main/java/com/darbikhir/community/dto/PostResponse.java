package com.darbikhir.community.dto;

import com.darbikhir.community.entity.Post;

import java.time.Instant;
import java.util.UUID;

/** A hidden post is only ever returned to its author, with the reason written by the moderator. */
public record PostResponse(
        UUID id,
        String communitySlug,
        String communityName,
        UUID authorId,
        String authorName,
        String title,
        String body,
        int score,
        int myVote,
        long commentCount,
        boolean hidden,
        String hiddenReason,
        Instant createdAt,
        Instant editedAt
) {
    public static PostResponse from(Post post, int myVote, long commentCount) {
        return new PostResponse(
                post.getId(),
                post.getCommunity().getSlug(),
                post.getCommunity().getName(),
                post.getAuthor().getId(),
                post.getAuthor().getFullName(),
                post.getTitle(),
                post.getBody(),
                post.getScore(),
                myVote,
                commentCount,
                post.isHidden(),
                post.getHiddenReason(),
                post.getCreatedAt(),
                post.getEditedAt());
    }
}
