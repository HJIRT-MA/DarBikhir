package com.darbikhir.crm.dto;

import com.darbikhir.crm.entity.Prospect;
import com.darbikhir.crm.entity.ProspectStage;
import com.darbikhir.listing.entity.Listing;

import java.time.Instant;
import java.util.UUID;

public record ProspectResponse(
        UUID id,
        String name,
        String phone,
        String notes,
        ProspectStage stage,
        UUID listingId,
        String listingTitle,
        UUID conversationId,
        Instant updatedAt
) {
    public static ProspectResponse from(Prospect prospect) {
        Listing listing = prospect.getListing();
        return new ProspectResponse(
                prospect.getId(),
                prospect.getName(),
                prospect.getPhone(),
                prospect.getNotes(),
                prospect.getStage(),
                listing == null ? null : listing.getId(),
                listing == null ? null : listing.getTitle(),
                prospect.getConversationId(),
                prospect.getUpdatedAt());
    }
}
