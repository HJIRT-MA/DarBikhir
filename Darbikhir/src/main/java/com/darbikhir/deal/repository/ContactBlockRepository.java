package com.darbikhir.deal.repository;

import com.darbikhir.deal.entity.ContactBlock;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface ContactBlockRepository extends JpaRepository<ContactBlock, ContactBlock.Key> {

    /** Blocks between the member and any of the others, in both directions. */
    @Query("""
            select b from ContactBlock b
            where (b.blockerId = :userId and b.blockedId in :otherIds)
               or (b.blockedId = :userId and b.blockerId in :otherIds)
            """)
    List<ContactBlock> findBetween(@Param("userId") UUID userId, @Param("otherIds") Collection<UUID> otherIds);

    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO contact_blocks (blocker_id, blocked_id, created_at) VALUES (:blockerId, :blockedId, :now)
            ON CONFLICT DO NOTHING
            """)
    int insertIfAbsent(
            @Param("blockerId") UUID blockerId, @Param("blockedId") UUID blockedId, @Param("now") Instant now);

    @Modifying
    @Query("delete from ContactBlock b where b.blockerId = :blockerId and b.blockedId = :blockedId")
    int remove(@Param("blockerId") UUID blockerId, @Param("blockedId") UUID blockedId);
}
