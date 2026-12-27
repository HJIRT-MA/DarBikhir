package com.darbikhir.deal.repository;

import com.darbikhir.deal.entity.Message;
import org.springframework.data.domain.Limit;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface MessageRepository extends JpaRepository<Message, UUID> {

    @Query("""
            select m from Message m join fetch m.sender
            where m.conversation.id = :conversationId and m.entryNumber > :after
            order by m.entryNumber
            """)
    List<Message> findAfter(@Param("conversationId") UUID conversationId, @Param("after") int after, Limit limit);

    /** Latest first. */
    @Query("""
            select m from Message m join fetch m.sender
            where m.conversation.id = :conversationId and m.entryNumber < :before
            order by m.entryNumber desc
            """)
    List<Message> findBefore(@Param("conversationId") UUID conversationId, @Param("before") int before, Limit limit);

    @Query("""
            select m from Message m join fetch m.sender
            where m.conversation.id in :conversationIds
              and m.entryNumber = (select max(x.entryNumber) from Message x where x.conversation = m.conversation)
            """)
    List<Message> findLatest(@Param("conversationIds") Collection<UUID> conversationIds);

    @Query("""
            select c.id as conversationId, count(m.id) as total from Message m join m.conversation c
            where c.id in :conversationIds and m.sender.id <> :userId
              and m.entryNumber > case when c.seeker.id = :userId then c.seekerReadNumber else c.ownerReadNumber end
            group by c.id
            """)
    List<UnreadCount> countUnread(
            @Param("conversationIds") Collection<UUID> conversationIds, @Param("userId") UUID userId);

    interface UnreadCount {
        UUID getConversationId();

        long getTotal();
    }
}
