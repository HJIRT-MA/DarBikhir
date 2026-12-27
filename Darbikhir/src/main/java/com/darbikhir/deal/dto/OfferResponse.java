package com.darbikhir.deal.dto;

import com.darbikhir.deal.entity.Offer;
import com.darbikhir.deal.entity.OfferStatus;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/** @param previousId the offer that this one answers, or null */
public record OfferResponse(
        UUID id,
        int number,
        boolean mine,
        UUID previousId,
        BigDecimal amount,
        LocalDate moveInDate,
        OfferStatus status,
        Instant createdAt,
        Instant expiresAt
) {
    public static OfferResponse from(Offer offer, UUID viewerId) {
        return new OfferResponse(
                offer.getId(),
                offer.getEntryNumber(),
                offer.isFrom(viewerId),
                offer.getPrevious() == null ? null : offer.getPrevious().getId(),
                offer.getAmount(),
                offer.getMoveInDate(),
                offer.getEffectiveStatus(),
                offer.getCreatedAt(),
                offer.getExpiresAt());
    }
}
