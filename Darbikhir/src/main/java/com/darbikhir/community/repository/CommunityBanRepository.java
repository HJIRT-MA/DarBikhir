package com.darbikhir.community.repository;

import com.darbikhir.community.entity.CommunityBan;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.Set;
import java.util.UUID;

public interface CommunityBanRepository extends JpaRepository<CommunityBan, CommunityBan.Key> {

    boolean existsByCommunitySlugAndUserId(String slug, UUID userId);

    @Query("select b.communitySlug from CommunityBan b where b.userId = :userId and b.communitySlug in :slugs")
    Set<String> findSlugs(@Param("userId") UUID userId, @Param("slugs") Collection<String> slugs);

    @Query(value = """
            select b from CommunityBan b join fetch b.user where b.communitySlug = :slug
            order by b.createdAt desc, b.userId
            """, countQuery = "select count(b.userId) from CommunityBan b where b.communitySlug = :slug")
    Page<CommunityBan> findIn(@Param("slug") String slug, Pageable pageable);

    @Modifying
    @Query("delete from CommunityBan b where b.communitySlug = :slug and b.userId = :userId")
    int remove(@Param("slug") String slug, @Param("userId") UUID userId);
}
