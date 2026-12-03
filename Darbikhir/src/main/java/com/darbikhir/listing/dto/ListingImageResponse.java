package com.darbikhir.listing.dto;

import com.darbikhir.listing.entity.ListingImage;

import java.time.Instant;
import java.util.UUID;

public record ListingImageResponse(
        UUID id,
        UUID listingId,
        String contentType,
        long sizeBytes,
        String downloadUrl,
        Instant createdAt
) {
    public static ListingImageResponse from(ListingImage image) {
        return new ListingImageResponse(
                image.getId(),
                image.getListing().getId(),
                image.getContentType(),
                image.getSizeBytes(),
                "/api/v1/listings/" + image.getListing().getId() + "/images/" + image.getId(),
                image.getCreatedAt()
        );
    }
}
