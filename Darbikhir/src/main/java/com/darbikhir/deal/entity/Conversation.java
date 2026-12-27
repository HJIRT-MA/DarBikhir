package com.darbikhir.deal.entity;

import com.darbikhir.listing.entity.Listing;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import org.hibernate.annotations.DynamicUpdate;

import java.time.Instant;
import java.util.UUID;

/** Private exchange between a seeker and the owner of a listing. Rows are inserted by the repository. */
@Entity
@DynamicUpdate
@Table(name = "conversations")
public class Conversation {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "listing_id", nullable = false, updatable = false)
    private Listing listing;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "seeker_id", nullable = false, updatable = false)
    private User seeker;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "owner_id", nullable = false, updatable = false)
    private User owner;

    /** Number of the latest message, offer or visit. */
    @Column(name = "last_number", nullable = false)
    private int lastNumber;

    @Column(name = "seeker_read_number", nullable = false)
    private int seekerReadNumber;

    @Column(name = "owner_read_number", nullable = false)
    private int ownerReadNumber;

    @Column(name = "last_activity_at", nullable = false)
    private Instant lastActivityAt;

    protected Conversation() {
    }

    /** Only call it while the row is locked: two entries must never share a number. */
    public int nextNumber() {
        this.lastActivityAt = Instant.now();
        return ++lastNumber;
    }

    /** Never goes backwards, and never beyond what exists. */
    public void markRead(UUID userId, int number) {
        int read = Math.min(number, lastNumber);
        if (isSeeker(userId)) {
            this.seekerReadNumber = Math.max(seekerReadNumber, read);
        } else {
            this.ownerReadNumber = Math.max(ownerReadNumber, read);
        }
    }

    public boolean isSeeker(UUID userId) {
        return seeker.getId().equals(userId);
    }

    public boolean hasParticipant(UUID userId) {
        return isSeeker(userId) || owner.getId().equals(userId);
    }

    /** Closed when the other participant is suspended or when a moderator hid the listing. */
    public boolean isOpenTo(UUID userId) {
        return otherThan(userId).getStatus() == UserStatus.ACTIVE && !listing.isHidden();
    }

    public User otherThan(UUID userId) {
        return isSeeker(userId) ? owner : seeker;
    }

    public UUID getId() {
        return id;
    }

    public Listing getListing() {
        return listing;
    }

    public int getLastNumber() {
        return lastNumber;
    }

    public Instant getLastActivityAt() {
        return lastActivityAt;
    }
}
