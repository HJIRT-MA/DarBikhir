package com.darbikhir.community.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.Immutable;

/** Communities are a fixed list, created by the database migrations. */
@Entity
@Immutable
@Table(name = "communities")
public class Community {

    @Id
    @Column(name = "slug", length = 40)
    private String slug;

    @Enumerated(EnumType.STRING)
    @Column(name = "kind", nullable = false, length = 16)
    private CommunityKind kind;

    @Column(name = "name", nullable = false, length = 80)
    private String name;

    @Column(name = "description", nullable = false, length = 255)
    private String description;

    @Column(name = "display_order", nullable = false)
    private int displayOrder;

    protected Community() {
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
}
