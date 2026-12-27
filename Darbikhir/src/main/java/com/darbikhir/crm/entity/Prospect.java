package com.darbikhir.crm.entity;

import com.darbikhir.listing.entity.Listing;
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

/** Possible client, known only to the semsar who wrote it down. */
@Entity
@Table(name = "prospects")
public class Prospect {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "semsar_id", nullable = false, updatable = false)
    private UUID semsarId;

    @Column(name = "name", nullable = false, length = 120)
    private String name;

    @Column(name = "phone", length = 32)
    private String phone;

    @Column(name = "notes", length = 2000)
    private String notes;

    @Enumerated(EnumType.STRING)
    @Column(name = "stage", nullable = false, length = 16)
    private ProspectStage stage = ProspectStage.NEW;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "listing_id")
    private Listing listing;

    @Column(name = "conversation_id")
    private UUID conversationId;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = createdAt;

    protected Prospect() {
    }

    public Prospect(UUID semsarId) {
        this.semsarId = semsarId;
    }

    public void update(String name, String phone, String notes, Listing listing, UUID conversationId) {
        this.name = name;
        this.phone = phone;
        this.notes = notes;
        this.listing = listing;
        this.conversationId = conversationId;
        this.updatedAt = Instant.now();
    }

    public void moveTo(ProspectStage stage) {
        this.stage = stage;
        this.updatedAt = Instant.now();
    }

    public UUID getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public String getPhone() {
        return phone;
    }

    public String getNotes() {
        return notes;
    }

    public ProspectStage getStage() {
        return stage;
    }

    public Listing getListing() {
        return listing;
    }

    public UUID getConversationId() {
        return conversationId;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
