package com.darbikhir.community.repository;

import com.darbikhir.community.entity.Comment;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface CommentRepository extends JpaRepository<Comment, UUID> {

    /** Comments the viewer can read, plus the removed ones that still have replies to show. */
    @Query("""
            select c from Comment c join fetch c.author a
            where c.post.id = :postId and c.parent is null
              and ((c.deletedAt is null
                    and ((c.hiddenAt is null and a.status = com.darbikhir.user.entity.UserStatus.ACTIVE)
                         or a.id = :viewerId))
                or exists (select r.id from Comment r join r.author ra
                    where r.parent = c and r.deletedAt is null
                      and ((r.hiddenAt is null and ra.status = com.darbikhir.user.entity.UserStatus.ACTIVE)
                           or ra.id = :viewerId)))
            """)
    Page<Comment> findThreads(@Param("postId") UUID postId, @Param("viewerId") UUID viewerId, Pageable pageable);

    @Query("""
            select r from Comment r join fetch r.author ra
            where r.parent.id in :parentIds and r.deletedAt is null
              and ((r.hiddenAt is null and ra.status = com.darbikhir.user.entity.UserStatus.ACTIVE)
                   or ra.id = :viewerId)
            order by r.createdAt, r.id
            """)
    List<Comment> findVisibleReplies(
            @Param("parentIds") Collection<UUID> parentIds, @Param("viewerId") UUID viewerId);

    @Query("""
            select c.post.id as postId, count(c.id) as total from Comment c join c.author a
            where c.post.id in :postIds and c.deletedAt is null and c.hiddenAt is null
              and a.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            group by c.post.id
            """)
    List<CommentCount> countVisible(@Param("postIds") Collection<UUID> postIds);

    boolean existsByParentId(UUID parentId);

    @Query("""
            select c from Comment c join fetch c.author join fetch c.post
            where c.hiddenAt is not null and c.deletedAt is null
            order by c.hiddenAt desc, c.id
            """)
    Page<Comment> findHidden(Pageable pageable);

    /** Keeps the row locked until the end of the transaction. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Comment c where c.id = :id")
    Optional<Comment> findLocked(@Param("id") UUID id);

    interface CommentCount {
        UUID getPostId();

        long getTotal();
    }
}
