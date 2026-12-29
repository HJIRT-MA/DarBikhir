package com.darbikhir.community.repository;

import com.darbikhir.community.entity.CommunityMember;
import com.darbikhir.community.entity.CommunityRole;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface CommunityMemberRepository extends JpaRepository<CommunityMember, CommunityMember.Key> {

    interface MemberCount {
        String getSlug();

        long getTotal();
    }

    @Query("""
            select m.communitySlug as slug, count(m.userId) as total from CommunityMember m
            where m.communitySlug in :slugs and m.user.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            group by m.communitySlug
            """)
    List<MemberCount> count(@Param("slugs") Collection<String> slugs);

    List<CommunityMember> findByUserIdAndCommunitySlugIn(UUID userId, Collection<String> slugs);

    boolean existsByCommunitySlugAndUserIdAndRole(String slug, UUID userId, CommunityRole role);

    /** Moderators first, then the oldest members. */
    @Query(value = """
            select m from CommunityMember m join fetch m.user u
            where m.communitySlug = :slug and u.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            order by case when m.role = com.darbikhir.community.entity.CommunityRole.MODERATOR then 0 else 1 end,
                m.joinedAt, m.userId
            """, countQuery = """
            select count(m.userId) from CommunityMember m
            where m.communitySlug = :slug and m.user.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            """)
    Page<CommunityMember> findActive(@Param("slug") String slug, Pageable pageable);

    @Query("""
            select m from CommunityMember m join fetch m.user u
            where m.communitySlug = :slug and u.status = com.darbikhir.user.entity.UserStatus.ACTIVE
              and m.role = com.darbikhir.community.entity.CommunityRole.MODERATOR
            order by m.joinedAt, m.userId
            """)
    List<CommunityMember> findModerators(@Param("slug") String slug);

    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO community_members (community_slug, user_id, role, joined_at)
            VALUES (:slug, :userId, :role, :now)
            ON CONFLICT DO NOTHING
            """)
    void insertIfAbsent(
            @Param("slug") String slug, @Param("userId") UUID userId, @Param("role") String role,
            @Param("now") Instant now);

    @Modifying
    @Query("update CommunityMember m set m.role = :role where m.communitySlug = :slug and m.userId = :userId")
    int setRole(@Param("slug") String slug, @Param("userId") UUID userId, @Param("role") CommunityRole role);

    @Modifying
    @Query("delete from CommunityMember m where m.communitySlug = :slug and m.userId = :userId")
    int remove(@Param("slug") String slug, @Param("userId") UUID userId);
}
