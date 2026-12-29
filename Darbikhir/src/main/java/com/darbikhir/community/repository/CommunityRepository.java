package com.darbikhir.community.repository;

import com.darbikhir.community.entity.Community;
import org.springframework.data.domain.Limit;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.UUID;

public interface CommunityRepository extends JpaRepository<Community, String> {

    /** The largest first. @param pattern LIKE pattern on the normalized name */
    @Query("""
            select c from Community c where c.nameKey like :pattern
            order by (select count(m.userId) from CommunityMember m where m.communitySlug = c.slug) desc,
                c.displayOrder asc nulls last, c.name
            """)
    List<Community> search(@Param("pattern") String pattern, Limit limit);

    @Query("""
            select c from Community c
            where c.slug in (select m.communitySlug from CommunityMember m where m.userId = :userId)
            order by c.name
            """)
    List<Community> findJoined(@Param("userId") UUID userId);

    boolean existsByNameKey(String nameKey);
}
