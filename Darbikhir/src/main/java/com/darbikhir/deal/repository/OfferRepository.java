package com.darbikhir.deal.repository;

import com.darbikhir.deal.entity.Offer;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface OfferRepository extends JpaRepository<Offer, UUID> {

    List<Offer> findByConversationIdOrderByEntryNumber(UUID conversationId);

    Optional<Offer> findByIdAndConversationId(UUID id, UUID conversationId);

    boolean existsByPendingKey(UUID conversationId);

    /**
     * Records the offers whose deadline has passed.
     *
     * @param conversationId null for every conversation
     */
    @Modifying
    @Query("""
            update versioned Offer o set o.status = com.darbikhir.deal.entity.OfferStatus.EXPIRED,
                o.pendingKey = null, o.settledAt = :now
            where o.status = com.darbikhir.deal.entity.OfferStatus.PENDING and o.expiresAt <= :now
              and (:conversationId is null or o.conversation.id = :conversationId)
            """)
    int expire(@Param("conversationId") UUID conversationId, @Param("now") Instant now);
}
