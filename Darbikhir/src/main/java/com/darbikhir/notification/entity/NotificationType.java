package com.darbikhir.notification.entity;

public enum NotificationType {
    NEW_MESSAGE,
    OFFER_RECEIVED,
    OFFER_COUNTERED,
    OFFER_ACCEPTED,
    OFFER_REFUSED,
    OFFER_CANCELLED,
    VISIT_PROPOSED,
    VISIT_CONFIRMED,
    VISIT_CANCELLED,
    /** Somebody commented a post of the recipient. */
    POST_REPLY,
    COMMENT_REPLY,
    POST_HIDDEN,
    COMMENT_HIDDEN,
    LISTING_HIDDEN,
    POST_RESTORED,
    COMMENT_RESTORED,
    LISTING_RESTORED,
    SEMSAR_APPROVED,
    SEMSAR_REFUSED,
    SEMSAR_REVOKED
}
