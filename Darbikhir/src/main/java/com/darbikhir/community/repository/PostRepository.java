package com.darbikhir.community.repository;

import com.darbikhir.community.entity.Post;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;
import java.util.UUID;

public interface PostRepository extends JpaRepository<Post, UUID>, JpaSpecificationExecutor<Post> {

    @Override
    @EntityGraph(attributePaths = {"author", "community", "listing", "listing.owner"})
    Page<Post> findAll(Specification<Post> spec, Pageable pageable);

    @Query("select p from Post p join fetch p.author join fetch p.community where p.id = :id")
    Optional<Post> findDetailed(@Param("id") UUID id);

    @Query("select p from Post p join fetch p.author where p.hiddenAt is not null order by p.hiddenAt desc, p.id")
    Page<Post> findHidden(Pageable pageable);

    @Query("""
            select p from Post p join fetch p.author
            where p.community.slug = :slug and p.hiddenByCommunity = true order by p.hiddenAt desc, p.id
            """)
    Page<Post> findHiddenByCommunity(@Param("slug") String slug, Pageable pageable);

    @Query("select count(p.id) from Post p where p.community.slug = :slug and p.pinned = true")
    long countPinned(@Param("slug") String slug);

    @Query("""
            select count(p.id) as total, coalesce(sum(p.score), 0) as score from Post p
            where p.author.id = :authorId and p.hiddenAt is null
            """)
    ContributionTotals totals(@Param("authorId") UUID authorId);

    /** Keeps the row locked until the end of the transaction. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select p from Post p where p.id = :id")
    Optional<Post> findLocked(@Param("id") UUID id);
}
