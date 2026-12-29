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

    /** Comments on the post that the viewer can read, plus the removed ones that still have replies to show. */
    @Query("""
            select c from Comment c join fetch c.author a
            where c.post.id = :postId and c.root is null
              and ((c.deletedAt is null
                    and ((c.hiddenAt is null and a.status = com.darbikhir.user.entity.UserStatus.ACTIVE
                          and not exists (select 1 from UserBlock b1
                              where b1.blockerId = :viewerId and b1.blockedId = a.id))
                         or a.id = :viewerId))
                or exists (select 1 from Comment r join r.author ra
                    where r.root = c and r.deletedAt is null
                    and ((r.hiddenAt is null and ra.status = com.darbikhir.user.entity.UserStatus.ACTIVE
                          and not exists (select 1 from UserBlock b2
                              where b2.blockerId = :viewerId and b2.blockedId = ra.id))
                         or ra.id = :viewerId)))
            """)
    Page<Comment> findThreads(@Param("postId") UUID postId, @Param("viewerId") UUID viewerId, Pageable pageable);

    /** All the replies of these threads, at every depth, even the removed ones: they link the others together. */
    @Query("""
            select r from Comment r join fetch r.author where r.root.id in :threadIds
            order by r.createdAt, r.id
            """)
    List<Comment> findReplies(@Param("threadIds") Collection<UUID> threadIds);

    interface CommentCount {
        UUID getPostId();

        long getTotal();
    }

    @Query("""
            select c.post.id as postId, count(c.id) as total from Comment c join c.author a
            where c.post.id in :postIds and c.deletedAt is null and c.hiddenAt is null
              and a.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            group by c.post.id
            """)
    List<CommentCount> countVisible(@Param("postIds") Collection<UUID> postIds);

    /** Comments of a member that everyone can read, the latest first. */
    @Query("""
            select c from Comment c join fetch c.author a join fetch c.post p join fetch p.community join p.author pa
            where a.id = :authorId and c.deletedAt is null and c.hiddenAt is null and p.hiddenAt is null
              and pa.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            order by c.createdAt desc, c.id
            """)
    Page<Comment> findVisibleBy(@Param("authorId") UUID authorId, Pageable pageable);

    @Query("""
            select count(c.id) as total, coalesce(sum(c.score), 0) as score from Comment c
            where c.author.id = :authorId and c.deletedAt is null and c.hiddenAt is null and c.post.hiddenAt is null
            """)
    ContributionTotals totals(@Param("authorId") UUID authorId);

    boolean existsByParentId(UUID parentId);

    @Query("""
            select c from Comment c join fetch c.author join fetch c.post
            where c.hiddenAt is not null and c.deletedAt is null
            order by c.hiddenAt desc, c.id
            """)
    Page<Comment> findHidden(Pageable pageable);

    @Query("""
            select c from Comment c join fetch c.author join fetch c.post p
            where p.community.slug = :slug and c.hiddenByCommunity = true and c.deletedAt is null
            order by c.hiddenAt desc, c.id
            """)
    Page<Comment> findHiddenByCommunity(@Param("slug") String slug, Pageable pageable);

    /** Keeps the row locked until the end of the transaction. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Comment c where c.id = :id")
    Optional<Comment> findLocked(@Param("id") UUID id);
}
