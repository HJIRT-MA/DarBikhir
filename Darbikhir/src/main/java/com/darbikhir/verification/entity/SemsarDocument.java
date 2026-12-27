package com.darbikhir.verification.entity;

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

import java.util.UUID;

@Entity
@Table(name = "semsar_documents")
public class SemsarDocument {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "application_id", nullable = false, updatable = false)
    private SemsarApplication application;

    @Enumerated(EnumType.STRING)
    @Column(name = "kind", nullable = false, updatable = false, length = 24)
    private DocumentKind kind;

    /** Null once the file is deleted. */
    @Column(name = "storage_key")
    private String storageKey;

    @Column(name = "content_type", nullable = false, length = 64)
    private String contentType;

    protected SemsarDocument() {
    }

    SemsarDocument(SemsarApplication application, DocumentKind kind, String storageKey, String contentType) {
        this.application = application;
        this.kind = kind;
        this.storageKey = storageKey;
        this.contentType = contentType;
    }

    void replaceFile(String storageKey, String contentType) {
        this.storageKey = storageKey;
        this.contentType = contentType;
    }

    void forgetFile() {
        this.storageKey = null;
    }

    public UUID getId() {
        return id;
    }

    public DocumentKind getKind() {
        return kind;
    }

    public String getStorageKey() {
        return storageKey;
    }

    public String getContentType() {
        return contentType;
    }
}
