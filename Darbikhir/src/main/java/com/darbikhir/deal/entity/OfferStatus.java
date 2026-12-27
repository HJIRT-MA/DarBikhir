package com.darbikhir.deal.entity;

public enum OfferStatus {
    PENDING,
    /** An agreement on the terms, not a signed lease. */
    ACCEPTED,
    REFUSED,
    /** Answered by another offer, linked to this one. */
    COUNTERED,
    EXPIRED,
    /** Withdrawn by its author. */
    CANCELLED
}
