package com.darbikhir.community.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

/** Created by the database migrations, or by a member who becomes its first moderator. */
@Entity
@Table(name = "communities")
public class Community {

    @Id
    @Column(name = "slug", length = 40)
    private String slug;

    @Enumerated(EnumType.STRING)
    @Column(name = "kind", nullable = false, updatable = false, length = 16)
    private CommunityKind kind;

    @Column(name = "name", nullable = false, updatable = false, length = 80)
    private String name;

    /** Name without accents, spaces or punctuation: unique, so a community cannot be created twice. */
    @Column(name = "name_key", nullable = false, unique = true, updatable = false, length = 80)
    private String nameKey;

    @Column(name = "description", nullable = false, length = 255)
    private String description;

    @Column(name = "rules", nullable = false, length = 2000)
    private String rules;

    /** Null for a community created by a member. */
    @Column(name = "display_order", updatable = false)
    private Integer displayOrder;

    @Column(name = "creator_id", updatable = false)
    private UUID creatorId;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected Community() {
    }

    public Community(String slug, CommunityKind kind, String name, String nameKey, UUID creatorId) {
        this.slug = slug;
        this.kind = kind;
        this.name = name;
        this.nameKey = nameKey;
        this.creatorId = creatorId;
        this.createdAt = Instant.now();
    }

    public void describe(String newDescription, String newRules) {
        this.description = newDescription;
        this.rules = newRules;
    }

    public boolean isCreatedBy(UUID userId) {
        return creatorId != null && creatorId.equals(userId);
    }

    public String getSlug() {
        return slug;
    }

    public CommunityKind getKind() {
        return kind;
    }

    public String getName() {
        return name;
    }

    public String getDescription() {
        return description;
    }

    public String getRules() {
        return rules;
    }
}
