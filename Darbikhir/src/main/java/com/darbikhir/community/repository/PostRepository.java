package com.darbikhir.community.repository;

import com.darbikhir.community.entity.Post;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;
import java.util.UUID;

public interface PostRepository extends JpaRepository<Post, UUID> {

    @Query("""
            select p from Post p join fetch p.author a join fetch p.community
            where p.community.slug = :slug
              and ((p.hiddenAt is null and a.status = com.darbikhir.user.entity.UserStatus.ACTIVE) or a.id = :viewerId)
            """)
    Page<Post> findVisible(@Param("slug") String slug, @Param("viewerId") UUID viewerId, Pageable pageable);

    @Query("select p from Post p join fetch p.author join fetch p.community where p.id = :id")
    Optional<Post> findDetailed(@Param("id") UUID id);

    @Query("select p from Post p join fetch p.author where p.hiddenAt is not null order by p.hiddenAt desc, p.id")
    Page<Post> findHidden(Pageable pageable);

    /** Keeps the row locked until the end of the transaction. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select p from Post p where p.id = :id")
    Optional<Post> findLocked(@Param("id") UUID id);
}
