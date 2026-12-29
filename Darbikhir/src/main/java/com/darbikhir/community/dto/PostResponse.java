package com.darbikhir.community.dto;

import com.darbikhir.community.entity.Post;
import com.darbikhir.community.entity.PostTag;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * A hidden post is only ever returned to its author, with the reason written by the moderator.
 *
 * @param canModerate true when the reader can moderate the community of the post
 */
public record PostResponse(
        UUID id,
        String communitySlug,
        String communityName,
        UUID authorId,
        String authorName,
        String title,
        String body,
        PostTag tag,
        String linkUrl,
        AttachedListing listing,
        List<PostImageResponse> images,
        int score,
        int myVote,
        long commentCount,
        boolean saved,
        boolean pinned,
        boolean locked,
        boolean canModerate,
        boolean hidden,
        String hiddenReason,
        Instant createdAt,
        Instant editedAt
) {
    public static PostResponse from(
            Post post, int myVote, long commentCount, boolean saved, boolean canModerate) {
        return new PostResponse(
                post.getId(),
                post.getCommunity().getSlug(),
                post.getCommunity().getName(),
                post.getAuthor().getId(),
                post.getAuthor().getFullName(),
                post.getTitle(),
                post.getBody(),
                post.getTag(),
                post.getLinkUrl(),
                AttachedListing.from(post.getListing()),
                post.getImages().stream().map(image -> PostImageResponse.from(post.getId(), image)).toList(),
                post.getScore(),
                myVote,
                commentCount,
                saved,
                post.isPinned(),
                post.isLocked(),
                canModerate,
                post.isHidden(),
                post.getHiddenReason(),
                post.getCreatedAt(),
                post.getEditedAt());
    }
}
