package com.darbikhir.community.entity;

import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import jakarta.persistence.Column;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.MappedSuperclass;

import java.time.Instant;
import java.util.UUID;

/** What posts and comments have in common: an author, a score, and a moderation state. */
@MappedSuperclass
public abstract class Contribution {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "author_id", nullable = false, updatable = false)
    private User author;

    /** Sum of the votes, recalculated under a row lock each time somebody votes. */
    @Column(name = "score", nullable = false)
    private int score;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "edited_at")
    private Instant editedAt;

    @Column(name = "hidden_at")
    private Instant hiddenAt;

    /** Written by the moderator and shown to the author. */
    @Column(name = "hidden_reason", length = 500)
    private String hiddenReason;

    /** True when the moderators of the community hid it: only then can they show it again. */
    @Column(name = "hidden_by_community", nullable = false)
    private boolean hiddenByCommunity;

    protected Contribution() {
    }

    protected Contribution(User author) {
        this.author = author;
        this.createdAt = Instant.now();
    }

    /** Decision of an administrator. It replaces the one of a community, which can then no longer undo it. */
    public void hide(String reason) {
        if (hiddenByCommunity) {
            restore();
        }
        if (hiddenAt == null) {
            this.hiddenAt = Instant.now();
            this.hiddenReason = reason;
        }
    }

    /** Decision of a moderator of the community. */
    public void hideByCommunity(String reason) {
        if (hiddenAt == null) {
            hide(reason);
            this.hiddenByCommunity = true;
        }
    }

    public void restore() {
        this.hiddenAt = null;
        this.hiddenReason = null;
        this.hiddenByCommunity = false;
    }

    public boolean isHidden() {
        return hiddenAt != null;
    }

    public boolean isHiddenByCommunity() {
        return hiddenByCommunity;
    }

    public boolean isVisibleToEveryone() {
        return !isHidden() && author.getStatus() == UserStatus.ACTIVE;
    }

    public boolean isVisibleTo(UUID viewerId) {
        return isVisibleToEveryone() || isWrittenBy(viewerId);
    }

    public boolean isWrittenBy(UUID userId) {
        return author.getId().equals(userId);
    }

    protected void markEdited() {
        this.editedAt = Instant.now();
    }

    public UUID getId() {
        return id;
    }

    public User getAuthor() {
        return author;
    }

    public int getScore() {
        return score;
    }

    public void setScore(int score) {
        this.score = score;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getEditedAt() {
        return editedAt;
    }

    public Instant getHiddenAt() {
        return hiddenAt;
    }

    public String getHiddenReason() {
        return hiddenReason;
    }
}
