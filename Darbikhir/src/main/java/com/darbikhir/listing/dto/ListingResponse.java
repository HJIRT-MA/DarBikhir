package com.darbikhir.listing.dto;

import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.entity.ListingStatus;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public record ListingResponse(
        UUID id,
        UUID ownerId,
        String ownerName,
        String title,
        String description,
        String city,
        String district,
        String address,
        BigDecimal price,
        String currency,
        PropertyType propertyType,
        RentalType rentalType,
        Integer bedrooms,
        Integer bathrooms,
        Double area,
        Boolean furnished,
        Boolean available,
        ListingStatus status,
        Instant createdAt,
        Instant updatedAt
) {
    public static ListingResponse from(Listing listing, boolean includePrivateAddress) {
        return new ListingResponse(
                listing.getId(),
                listing.getOwner().getId(),
                listing.getOwner().getFullName(),
                listing.getTitle(),
                listing.getDescription(),
                listing.getCity(),
                listing.getDistrict(),
                includePrivateAddress ? listing.getAddress() : null,
                listing.getPrice(),
                listing.getCurrency(),
                listing.getPropertyType(),
                listing.getRentalType(),
                listing.getBedrooms(),
                listing.getBathrooms(),
                listing.getArea(),
                listing.getFurnished(),
                listing.getAvailable(),
                listing.getStatus(),
                listing.getCreatedAt(),
                listing.getUpdatedAt()
        );
    }
}
