package com.darbikhir.deal.entity;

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
import jakarta.persistence.Version;

import java.time.Instant;
import java.util.UUID;

/** To move a visit, cancel it and propose another date. */
@Entity
@Table(name = "visits")
public class Visit {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "conversation_id", nullable = false, updatable = false)
    private Conversation conversation;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "author_id", nullable = false, updatable = false)
    private User author;

    @Column(name = "entry_number", nullable = false, updatable = false)
    private int entryNumber;

    @Column(name = "scheduled_at", nullable = false, updatable = false)
    private Instant scheduledAt;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private VisitStatus status = VisitStatus.PROPOSED;

    @Version
    @Column(name = "version", nullable = false)
    private long version;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected Visit() {
    }

    public Visit(Conversation conversation, User author, Instant scheduledAt) {
        this.conversation = conversation;
        this.author = author;
        this.entryNumber = conversation.nextNumber();
        this.scheduledAt = scheduledAt;
        this.createdAt = Instant.now();
    }

    public void confirm() {
        this.status = VisitStatus.CONFIRMED;
    }

    public void cancel() {
        this.status = VisitStatus.CANCELLED;
    }

    public boolean isPast() {
        return !scheduledAt.isAfter(Instant.now());
    }

    public boolean isFrom(UUID userId) {
        return author.getId().equals(userId);
    }

    public UUID getId() {
        return id;
    }

    public int getEntryNumber() {
        return entryNumber;
    }

    public Instant getScheduledAt() {
        return scheduledAt;
    }

    public VisitStatus getStatus() {
        return status;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
