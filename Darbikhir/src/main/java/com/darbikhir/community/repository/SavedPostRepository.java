package com.darbikhir.community.repository;

import com.darbikhir.community.entity.Post;
import com.darbikhir.community.entity.SavedPost;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.Set;
import java.util.UUID;

public interface SavedPostRepository extends JpaRepository<SavedPost, SavedPost.Key> {

    @Query("select s.postId from SavedPost s where s.userId = :userId and s.postId in :postIds")
    Set<UUID> findSavedIds(@Param("userId") UUID userId, @Param("postIds") Collection<UUID> postIds);

    /** Posts that the member can still read, the last saved first. */
    @Query("""
            select p from SavedPost s join s.post p join fetch p.author a join fetch p.community
            where s.userId = :userId
              and ((p.hiddenAt is null and a.status = com.darbikhir.user.entity.UserStatus.ACTIVE) or a.id = :userId)
            order by s.createdAt desc, p.id
            """)
    Page<Post> findReadable(@Param("userId") UUID userId, Pageable pageable);

    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO saved_posts (user_id, post_id, created_at) VALUES (:userId, :postId, :now)
            ON CONFLICT DO NOTHING
            """)
    void insertIfAbsent(@Param("userId") UUID userId, @Param("postId") UUID postId, @Param("now") Instant now);

    @Modifying
    @Query("delete from SavedPost s where s.userId = :userId and s.postId = :postId")
    void remove(@Param("userId") UUID userId, @Param("postId") UUID postId);
}
