package com.darbikhir.community.repository;

import com.darbikhir.community.entity.UserBlock;
import com.darbikhir.user.entity.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Set;
import java.util.UUID;

public interface UserBlockRepository extends JpaRepository<UserBlock, UserBlock.Key> {

    boolean existsByBlockerIdAndBlockedId(UUID blockerId, UUID blockedId);

    @Query("select b.blockedId from UserBlock b where b.blockerId = :blockerId")
    Set<UUID> findBlockedIds(@Param("blockerId") UUID blockerId);

    @Query(value = """
            select u from UserBlock b join b.blocked u where b.blockerId = :blockerId
            order by b.createdAt desc, u.id
            """, countQuery = "select count(b.blockedId) from UserBlock b where b.blockerId = :blockerId")
    Page<User> findBlocked(@Param("blockerId") UUID blockerId, Pageable pageable);

    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO user_blocks (blocker_id, blocked_id, created_at) VALUES (:blockerId, :blockedId, :now)
            ON CONFLICT DO NOTHING
            """)
    void insertIfAbsent(
            @Param("blockerId") UUID blockerId, @Param("blockedId") UUID blockedId, @Param("now") Instant now);

    @Modifying
    @Query("delete from UserBlock b where b.blockerId = :blockerId and b.blockedId = :blockedId")
    void remove(@Param("blockerId") UUID blockerId, @Param("blockedId") UUID blockedId);
}
