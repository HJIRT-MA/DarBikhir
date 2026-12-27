package com.darbikhir.pro.dto;

import com.darbikhir.verification.entity.ProofType;

import java.time.Instant;
import java.util.UUID;

/**
 * Public page, without any contact detail.
 *
 * @param verifiedAt when an administrator checked the identity card and the professional proof
 */
public record SemsarPageResponse(
        UUID userId,
        String fullName,
        String city,
        String agencyName,
        String activityZone,
        String presentation,
        Instant verifiedAt,
        ProofType proofType,
        long publishedListings
) {
}
