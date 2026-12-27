package com.darbikhir.listing.dto;

import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.ListingStatus;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public record ListingResponse(
        UUID id,
        UUID ownerId,
        String ownerName,
        boolean ownerVerified,
        String title,
        String description,
        String city,
        String district,
        String address,
        BigDecimal price,
        PropertyType propertyType,
        RentalType rentalType,
        int bedrooms,
        int bathrooms,
        int area,
        boolean furnished,
        LocalDate availableFrom,
        List<ListingFeature> features,
        ListingStatus status,
        List<ListingImageResponse> images,
        boolean favorite,
        boolean hidden,
        String hiddenReason,
        Instant publishedAt,
        Instant createdAt,
        Instant updatedAt
) {
    /**
     * @param viewerId user reading the listing. The address and the moderation reason are reserved for the owner.
     */
    public static ListingResponse from(Listing listing, UUID viewerId, boolean favorite) {
        boolean ownListing = listing.isOwnedBy(viewerId);
        return new ListingResponse(
                listing.getId(),
                listing.getOwner().getId(),
                listing.getOwner().getFullName(),
                listing.getOwner().isVerifiedSemsar(),
                listing.getTitle(),
                listing.getDescription(),
                listing.getCity(),
                listing.getDistrict(),
                ownListing ? listing.getAddress() : null,
                listing.getPrice(),
                listing.getPropertyType(),
                listing.getRentalType(),
                listing.getBedrooms(),
                listing.getBathrooms(),
                listing.getArea(),
                listing.isFurnished(),
                listing.getAvailableFrom(),
                listing.getFeatures().stream().sorted().toList(),
                listing.getStatus(),
                listing.getImages().stream().map(ListingImageResponse::from).toList(),
                favorite,
                listing.isHidden(),
                ownListing ? listing.getHiddenReason() : null,
                listing.getPublishedAt(),
                listing.getCreatedAt(),
                listing.getUpdatedAt());
    }
}
