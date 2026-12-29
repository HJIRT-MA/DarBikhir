package com.darbikhir.community.service;

import com.darbikhir.community.dto.CommentResponse;
import com.darbikhir.community.entity.Comment;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

/** Builds the replies of the comments of one page, as one reader can see them. */
record CommentTree(
        Map<UUID, List<Comment>> repliesByParent, Map<UUID, Integer> votes, Set<UUID> blockedIds, UUID viewerId) {

    /**
     * A comment that the reader cannot see leaves an empty place when it still has replies to show,
     * and nothing at all otherwise.
     */
    Optional<CommentResponse> show(Comment comment) {
        List<CommentResponse> replies = repliesByParent.getOrDefault(comment.getId(), List.of()).stream()
                .map(this::show)
                .flatMap(Optional::stream)
                .toList();
        if (comment.isVisibleTo(viewerId) && !blockedIds.contains(comment.getAuthor().getId())) {
            return Optional.of(CommentResponse.from(comment, votes.getOrDefault(comment.getId(), 0), replies));
        }
        return replies.isEmpty() ? Optional.empty() : Optional.of(CommentResponse.removed(comment, replies));
    }
}
