package com.darbikhir.community.repository;

import com.darbikhir.community.entity.PostVote;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface PostVoteRepository extends JpaRepository<PostVote, PostVote.Key> {

    List<PostVote> findByUserIdAndPostIdIn(UUID userId, Collection<UUID> postIds);

    @Query("select coalesce(sum(v.direction), 0) from PostVote v where v.postId = :postId")
    long score(@Param("postId") UUID postId);
}
