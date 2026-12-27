package com.darbikhir.moderation.dto;

import com.darbikhir.community.entity.Comment;
import com.darbikhir.community.entity.Post;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.moderation.entity.ReportTargetType;

import java.time.Instant;
import java.util.UUID;

/** A hidden content, as administrators see it. For a comment, the title is the one of its post. */
public record HiddenContentResponse(
        ReportTargetType type,
        UUID id,
        String title,
        String text,
        String authorName,
        String hiddenReason,
        Instant hiddenAt,
        boolean automatic
) {
    public static HiddenContentResponse from(Post post) {
        return new HiddenContentResponse(ReportTargetType.POST, post.getId(), post.getTitle(), post.getBody(),
                post.getAuthor().getFullName(), post.getHiddenReason(), post.getHiddenAt(),
                post.isHiddenAutomatically());
    }

    public static HiddenContentResponse from(Comment comment) {
        return new HiddenContentResponse(ReportTargetType.COMMENT, comment.getId(), comment.getPost().getTitle(),
                comment.getBody(), comment.getAuthor().getFullName(), comment.getHiddenReason(),
                comment.getHiddenAt(), false);
    }

    public static HiddenContentResponse from(Listing listing) {
        return new HiddenContentResponse(ReportTargetType.LISTING, listing.getId(), listing.getTitle(),
                listing.getDescription(), listing.getOwner().getFullName(), listing.getHiddenReason(),
                listing.getHiddenAt(), false);
    }
}
