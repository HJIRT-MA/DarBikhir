package com.darbikhir.community.dto;

import com.darbikhir.community.entity.Comment;

import java.time.Instant;
import java.util.UUID;

/** A comment in the profile of its author, with the post it belongs to. */
public record MemberCommentResponse(
        UUID id,
        UUID postId,
        String postTitle,
        String communityName,
        String body,
        int score,
        Instant createdAt
) {
    public static MemberCommentResponse from(Comment comment) {
        return new MemberCommentResponse(comment.getId(), comment.getPost().getId(), comment.getPost().getTitle(),
                comment.getPost().getCommunity().getName(), comment.getBody(), comment.getScore(),
                comment.getCreatedAt());
    }
}
