package com.darbikhir.verification.entity;

public enum ApplicationStatus {
    DRAFT,
    PENDING,
    APPROVED,
    REFUSED,
    /** Approved, then withdrawn by an administrator. */
    REVOKED
}
