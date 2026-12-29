package com.darbikhir.community.dto;

import com.darbikhir.community.entity.Comment;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * @param removed true for a placeholder: the comment was deleted or hidden, or its author is suspended or blocked,
 *                but its replies are still shown. It says nothing about the author or the cause.
 */
public record CommentResponse(
        UUID id,
        UUID authorId,
        String authorName,
        String body,
        int score,
        int myVote,
        boolean removed,
        boolean hidden,
        String hiddenReason,
        Instant createdAt,
        Instant editedAt,
        List<CommentResponse> replies
) {
    public static CommentResponse from(Comment comment, int myVote, List<CommentResponse> replies) {
        return new CommentResponse(
                comment.getId(),
                comment.getAuthor().getId(),
                comment.getAuthor().getFullName(),
                comment.getBody(),
                comment.getScore(),
                myVote,
                false,
                comment.isHidden(),
                comment.getHiddenReason(),
                comment.getCreatedAt(),
                comment.getEditedAt(),
                replies);
    }

    public static CommentResponse removed(Comment comment, List<CommentResponse> replies) {
        return new CommentResponse(
                comment.getId(), null, null, null, 0, 0, true, false, null, comment.getCreatedAt(), null, replies);
    }
}
