package com.darbikhir.verification.entity;

import com.darbikhir.user.entity.User;
import jakarta.persistence.CascadeType;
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
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;

/** Request of a member who wants to be recognised as a semsar. */
@Entity
@Table(name = "semsar_applications")
public class SemsarApplication {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "applicant_id", nullable = false, updatable = false)
    private User applicant;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private ApplicationStatus status = ApplicationStatus.DRAFT;

    /** Unique until the decision, null afterwards. */
    @Column(name = "open_key", unique = true)
    private UUID openKey;

    @Enumerated(EnumType.STRING)
    @Column(name = "proof_type", length = 32)
    private ProofType proofType;

    /** Why the application was refused, or the approval withdrawn. */
    @Column(name = "reason", length = 500)
    private String reason;

    @Column(name = "decided_by")
    private UUID decidedBy;

    @Column(name = "revoked_by")
    private UUID revokedBy;

    @Version
    @Column(name = "version", nullable = false)
    private long version;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = createdAt;

    @Column(name = "submitted_at")
    private Instant submittedAt;

    @Column(name = "decided_at")
    private Instant decidedAt;

    @Column(name = "revoked_at")
    private Instant revokedAt;

    /** When the files must be deleted. */
    @Column(name = "purge_at")
    private Instant purgeAt;

    @OneToMany(mappedBy = "application", cascade = CascadeType.ALL, orphanRemoval = true)
    private List<SemsarDocument> documents = new ArrayList<>();

    protected SemsarApplication() {
    }

    public SemsarApplication(User applicant) {
        this.applicant = applicant;
        this.openKey = applicant.getId();
    }

    /** @return the key of the file that this one replaces */
    public Optional<String> putDocument(DocumentKind kind, String storageKey, String contentType) {
        this.updatedAt = Instant.now();
        Optional<SemsarDocument> existing = documents.stream().filter(d -> d.getKind() == kind).findFirst();
        if (existing.isEmpty()) {
            documents.add(new SemsarDocument(this, kind, storageKey, contentType));
            return Optional.empty();
        }
        String replaced = existing.get().getStorageKey();
        existing.get().replaceFile(storageKey, contentType);
        return Optional.ofNullable(replaced);
    }

    public boolean isComplete() {
        return documents.size() == DocumentKind.values().length;
    }

    public void submit(ProofType proofType) {
        this.status = ApplicationStatus.PENDING;
        this.proofType = proofType;
        this.submittedAt = Instant.now();
        this.updatedAt = submittedAt;
    }

    /** @param refusalReason null to approve */
    public void decide(UUID adminId, String refusalReason, Duration documentRetention) {
        this.status = refusalReason == null ? ApplicationStatus.APPROVED : ApplicationStatus.REFUSED;
        this.reason = refusalReason;
        this.openKey = null;
        this.decidedBy = adminId;
        this.decidedAt = Instant.now();
        this.updatedAt = decidedAt;
        this.purgeAt = decidedAt.plus(documentRetention);
    }

    public void revoke(UUID adminId, String reason) {
        this.status = ApplicationStatus.REVOKED;
        this.reason = reason;
        this.revokedBy = adminId;
        this.revokedAt = Instant.now();
        this.updatedAt = revokedAt;
    }

    /** @return the keys of the files to delete */
    public List<String> forgetFiles() {
        List<String> keys = documents.stream().map(SemsarDocument::getStorageKey).filter(Objects::nonNull).toList();
        documents.forEach(SemsarDocument::forgetFile);
        return keys;
    }

    public boolean isFrom(UUID userId) {
        return applicant.getId().equals(userId);
    }

    /** True until an administrator decides. */
    public boolean isOpen() {
        return openKey != null;
    }

    public UUID getId() {
        return id;
    }

    public User getApplicant() {
        return applicant;
    }

    public ApplicationStatus getStatus() {
        return status;
    }

    public ProofType getProofType() {
        return proofType;
    }

    public String getReason() {
        return reason;
    }

    public Instant getSubmittedAt() {
        return submittedAt;
    }

    public Instant getDecidedAt() {
        return decidedAt;
    }

    public Instant getPurgeAt() {
        return purgeAt;
    }

    public List<SemsarDocument> getDocuments() {
        return List.copyOf(documents);
    }
}
