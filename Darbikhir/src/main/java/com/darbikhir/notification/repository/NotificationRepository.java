package com.darbikhir.notification.repository;

import com.darbikhir.notification.entity.Notification;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.Set;
import java.util.UUID;

public interface NotificationRepository extends JpaRepository<Notification, UUID> {

    @Query(value = """
            select n from Notification n left join fetch n.actor left join fetch n.listing
            where n.recipient.id = :userId
            order by n.createdAt desc, n.id
            """, countQuery = "select count(n.id) from Notification n where n.recipient.id = :userId")
    Page<Notification> findMine(@Param("userId") UUID userId, Pageable pageable);

    long countByRecipientIdAndReadAtIsNull(UUID recipientId);

    boolean existsByIdAndRecipientId(UUID id, UUID recipientId);

    @Query("""
            select distinct n.conversationId from Notification n
            where n.recipient.id = :userId and n.readAt is null and n.conversationId in :conversationIds
            """)
    Set<UUID> findConversationsWithNews(
            @Param("userId") UUID userId, @Param("conversationIds") Collection<UUID> conversationIds);

    /** @return 1 when an unread notification about new messages was brought up to date, 0 when there is none */
    @Modifying
    @Query("""
            update Notification n set n.createdAt = :now
            where n.recipient.id = :userId and n.conversationId = :conversationId and n.readAt is null
              and n.type = com.darbikhir.notification.entity.NotificationType.NEW_MESSAGE
            """)
    int refreshNewMessage(
            @Param("userId") UUID userId, @Param("conversationId") UUID conversationId, @Param("now") Instant now);

    @Modifying
    @Query("update Notification n set n.readAt = :now where n.id = :id and n.readAt is null")
    void markRead(@Param("id") UUID id, @Param("now") Instant now);

    @Modifying
    @Query("""
            update Notification n set n.readAt = :now
            where n.recipient.id = :userId and n.conversationId = :conversationId and n.readAt is null
            """)
    void markConversationRead(
            @Param("userId") UUID userId, @Param("conversationId") UUID conversationId, @Param("now") Instant now);

    @Modifying
    @Query("update Notification n set n.readAt = :now where n.recipient.id = :userId and n.readAt is null")
    void markAllRead(@Param("userId") UUID userId, @Param("now") Instant now);
}
