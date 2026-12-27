-- open_key holds the applicant while the application is a draft or waits for a decision, and is null
-- afterwards: its unique constraint allows one open application per member.
CREATE TABLE semsar_applications (
    id UUID PRIMARY KEY,
    applicant_id UUID NOT NULL,
    status VARCHAR(16) NOT NULL,
    open_key UUID UNIQUE,
    proof_type VARCHAR(32),
    reason VARCHAR(500),
    decided_by UUID,
    revoked_by UUID,
    version BIGINT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    submitted_at TIMESTAMP WITH TIME ZONE,
    decided_at TIMESTAMP WITH TIME ZONE,
    revoked_at TIMESTAMP WITH TIME ZONE,
    purge_at TIMESTAMP WITH TIME ZONE,
    CONSTRAINT fk_semsar_applications_applicant FOREIGN KEY (applicant_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_semsar_applications_decided_by FOREIGN KEY (decided_by) REFERENCES users (id) ON DELETE SET NULL,
    CONSTRAINT fk_semsar_applications_revoked_by FOREIGN KEY (revoked_by) REFERENCES users (id) ON DELETE SET NULL,
    CONSTRAINT chk_semsar_applications_state CHECK (
        (status = 'DRAFT' AND open_key IS NOT NULL AND decided_at IS NULL)
        OR (status = 'PENDING' AND open_key IS NOT NULL AND submitted_at IS NOT NULL AND proof_type IS NOT NULL
            AND decided_at IS NULL)
        OR (status = 'APPROVED' AND open_key IS NULL AND decided_at IS NOT NULL AND purge_at IS NOT NULL)
        OR (status IN ('REFUSED', 'REVOKED') AND open_key IS NULL AND decided_at IS NOT NULL
            AND purge_at IS NOT NULL AND reason IS NOT NULL))
);

CREATE INDEX idx_semsar_applications_applicant ON semsar_applications (applicant_id, created_at);
CREATE INDEX idx_semsar_applications_status ON semsar_applications (status, submitted_at);

-- storage_key becomes null when the file is deleted; the row keeps what was provided.
CREATE TABLE semsar_documents (
    id UUID PRIMARY KEY,
    application_id UUID NOT NULL,
    kind VARCHAR(24) NOT NULL,
    storage_key VARCHAR(255),
    content_type VARCHAR(64) NOT NULL,
    CONSTRAINT fk_semsar_documents_application FOREIGN KEY (application_id)
        REFERENCES semsar_applications (id) ON DELETE CASCADE,
    CONSTRAINT uq_semsar_documents_kind UNIQUE (application_id, kind),
    CONSTRAINT chk_semsar_documents_kind CHECK (kind IN ('ID_FRONT', 'ID_BACK', 'PROFESSIONAL_PROOF'))
);
