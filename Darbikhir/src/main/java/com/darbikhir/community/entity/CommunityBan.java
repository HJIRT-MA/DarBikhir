package com.darbikhir.community.entity;

import com.darbikhir.user.entity.User;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.time.Instant;
import java.util.UUID;

/** A member who can read a community but no longer take part in it. */
@Entity
@Table(name = "community_bans")
@IdClass(CommunityBan.Key.class)
public class CommunityBan {

    @Id
    @Column(name = "community_slug", length = 40)
    private String communitySlug;

    @Id
    @Column(name = "user_id")
    private UUID userId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id", insertable = false, updatable = false)
    private User user;

    @Column(name = "reason", nullable = false, length = 500)
    private String reason;

    @Column(name = "banned_by")
    private UUID bannedBy;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected CommunityBan() {
    }

    public CommunityBan(String communitySlug, UUID userId, String reason, UUID bannedBy) {
        this.communitySlug = communitySlug;
        this.userId = userId;
        this.reason = reason;
        this.bannedBy = bannedBy;
        this.createdAt = Instant.now();
    }

    public User getUser() {
        return user;
    }

    public String getReason() {
        return reason;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public record Key(String communitySlug, UUID userId) implements Serializable {
    }
}
