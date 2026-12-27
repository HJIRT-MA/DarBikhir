package com.darbikhir.deal.repository;

import com.darbikhir.deal.entity.Conversation;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface ConversationRepository extends JpaRepository<Conversation, UUID> {

    /** @param listingId null for all the listings */
    @Query("""
            select c from Conversation c join fetch c.listing l join fetch c.seeker s join fetch c.owner o
            where (s.id = :userId or o.id = :userId) and (:listingId is null or l.id = :listingId)
            order by c.lastActivityAt desc, c.id
            """)
    Page<Conversation> findMine(
            @Param("userId") UUID userId, @Param("listingId") UUID listingId, Pageable pageable);

    /** Keeps the row locked until the end of the transaction. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Conversation c where c.id = :id")
    Optional<Conversation> findLocked(@Param("id") UUID id);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Conversation c where c.listing.id = :listingId and c.seeker.id = :seekerId")
    Optional<Conversation> findLocked(@Param("listingId") UUID listingId, @Param("seekerId") UUID seekerId);

    /** @return 1 when the conversation was created, 0 when it already existed */
    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO conversations (id, listing_id, seeker_id, owner_id, created_at, last_activity_at)
            VALUES (:id, :listingId, :seekerId, :ownerId, :now, :now)
            ON CONFLICT DO NOTHING
            """)
    int insertIfAbsent(
            @Param("id") UUID id,
            @Param("listingId") UUID listingId,
            @Param("seekerId") UUID seekerId,
            @Param("ownerId") UUID ownerId,
            @Param("now") Instant now);
}
