package com.darbikhir.listing.entity;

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

/** Read model of the favorites; rows are written by the idempotent queries of the repository. */
@Entity
@Table(name = "listing_favorites")
@IdClass(ListingFavorite.Key.class)
public class ListingFavorite {

    @Id
    @Column(name = "user_id")
    private UUID userId;

    @Id
    @Column(name = "listing_id")
    private UUID listingId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "listing_id", insertable = false, updatable = false)
    private Listing listing;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected ListingFavorite() {
    }

    public record Key(UUID userId, UUID listingId) implements Serializable {
    }
}
