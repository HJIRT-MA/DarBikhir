package com.darbikhir.community.repository;

import com.darbikhir.community.entity.CommentVote;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface CommentVoteRepository extends JpaRepository<CommentVote, CommentVote.Key> {

    List<CommentVote> findByUserIdAndCommentIdIn(UUID userId, Collection<UUID> commentIds);

    @Query("select coalesce(sum(v.direction), 0) from CommentVote v where v.commentId = :commentId")
    long score(@Param("commentId") UUID commentId);
}
