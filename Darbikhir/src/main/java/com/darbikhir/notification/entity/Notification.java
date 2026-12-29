package com.darbikhir.notification.entity;

import com.darbikhir.listing.entity.Listing;
import com.darbikhir.user.entity.User;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "notifications")
public class Notification {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "recipient_id", nullable = false, updatable = false)
    private User recipient;

    @Enumerated(EnumType.STRING)
    @Column(name = "type", nullable = false, updatable = false, length = 32)
    private NotificationType type;

    /** The other participant of a conversation, or who replied; null for a decision of the moderators. */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "actor_id", updatable = false)
    private User actor;

    @Column(name = "conversation_id", updatable = false)
    private UUID conversationId;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "listing_id", updatable = false)
    private Listing listing;

    /** For a comment, the post it belongs to. */
    @Column(name = "post_id", updatable = false)
    private UUID postId;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    @Column(name = "read_at")
    private Instant readAt;

    protected Notification() {
    }

    private Notification(User recipient, NotificationType type) {
        this.recipient = recipient;
        this.type = type;
    }

    public static Notification inConversation(
            NotificationType type, User recipient, User actor, UUID conversationId, Listing listing) {
        Notification notification = new Notification(recipient, type);
        notification.actor = actor;
        notification.conversationId = conversationId;
        notification.listing = listing;
        return notification;
    }

    public static Notification aboutPost(NotificationType type, User recipient, UUID postId) {
        Notification notification = new Notification(recipient, type);
        notification.postId = postId;
        return notification;
    }

    public static Notification aboutReply(NotificationType type, User recipient, User actor, UUID postId) {
        Notification notification = aboutPost(type, recipient, postId);
        notification.actor = actor;
        return notification;
    }

    public static Notification aboutAccount(NotificationType type, User recipient) {
        return new Notification(recipient, type);
    }

    public static Notification aboutListing(NotificationType type, Listing listing) {
        Notification notification = new Notification(listing.getOwner(), type);
        notification.listing = listing;
        return notification;
    }

    public UUID getId() {
        return id;
    }

    public User getRecipient() {
        return recipient;
    }

    public NotificationType getType() {
        return type;
    }

    public User getActor() {
        return actor;
    }

    public UUID getConversationId() {
        return conversationId;
    }

    public Listing getListing() {
        return listing;
    }

    public UUID getPostId() {
        return postId;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public boolean isRead() {
        return readAt != null;
    }
}
