package com.darbikhir.community.entity;

import com.darbikhir.user.entity.User;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.time.Instant;
import java.util.UUID;

/** Read model of the members; rows are written by the idempotent queries of the repository. */
@Entity
@Table(name = "community_members")
@IdClass(CommunityMember.Key.class)
public class CommunityMember {

    @Id
    @Column(name = "community_slug", length = 40)
    private String communitySlug;

    @Id
    @Column(name = "user_id")
    private UUID userId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id", insertable = false, updatable = false)
    private User user;

    @Enumerated(EnumType.STRING)
    @Column(name = "role", nullable = false, length = 16)
    private CommunityRole role;

    @Column(name = "joined_at", nullable = false, updatable = false)
    private Instant joinedAt;

    protected CommunityMember() {
    }

    public String getCommunitySlug() {
        return communitySlug;
    }

    public User getUser() {
        return user;
    }

    public CommunityRole getRole() {
        return role;
    }

    public Instant getJoinedAt() {
        return joinedAt;
    }

    public record Key(String communitySlug, UUID userId) implements Serializable {
    }
}
