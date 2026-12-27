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

import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/** Proposed rent. Its terms never change: a counter-offer is another offer. */
@Entity
@Table(name = "offers")
public class Offer {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "conversation_id", nullable = false, updatable = false)
    private Conversation conversation;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "author_id", nullable = false, updatable = false)
    private User author;

    /** The offer that this one answers, or null. */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "previous_offer_id", updatable = false)
    private Offer previous;

    @Column(name = "entry_number", nullable = false, updatable = false)
    private int entryNumber;

    @Column(name = "amount", nullable = false, updatable = false, precision = 12, scale = 2)
    private BigDecimal amount;

    @Column(name = "move_in_date", updatable = false)
    private LocalDate moveInDate;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private OfferStatus status = OfferStatus.PENDING;

    /** Unique while the offer is pending, null once it is settled. */
    @Column(name = "pending_key", unique = true)
    private UUID pendingKey;

    /** Refuses an answer based on an outdated state. */
    @Version
    @Column(name = "version", nullable = false)
    private long version;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "expires_at", nullable = false, updatable = false)
    private Instant expiresAt;

    @Column(name = "settled_at")
    private Instant settledAt;

    protected Offer() {
    }

    public Offer(
            Conversation conversation,
            User author,
            Offer previous,
            BigDecimal amount,
            LocalDate moveInDate,
            Duration validity) {
        this.conversation = conversation;
        this.author = author;
        this.previous = previous;
        this.entryNumber = conversation.nextNumber();
        this.amount = amount;
        this.moveInDate = moveInDate;
        this.pendingKey = conversation.getId();
        this.createdAt = Instant.now();
        this.expiresAt = createdAt.plus(validity);
    }

    public void settle(OfferStatus outcome) {
        this.status = outcome;
        this.pendingKey = null;
        this.settledAt = Instant.now();
    }

    /** The deadline decides, even when the scheduled job has not updated the row yet. */
    public OfferStatus getEffectiveStatus() {
        return status == OfferStatus.PENDING && !expiresAt.isAfter(Instant.now()) ? OfferStatus.EXPIRED : status;
    }

    public boolean isFrom(UUID userId) {
        return author.getId().equals(userId);
    }

    public UUID getId() {
        return id;
    }

    public Offer getPrevious() {
        return previous;
    }

    public int getEntryNumber() {
        return entryNumber;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public LocalDate getMoveInDate() {
        return moveInDate;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }
}
