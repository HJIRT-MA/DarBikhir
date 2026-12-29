package com.darbikhir.community.dto;

import com.darbikhir.listing.dto.ListingImageResponse;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.entity.RentalType;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * Preview of the listing attached to a post.
 *
 * @param available false when the listing is no longer online; everything but the id is then empty
 */
public record AttachedListing(
        UUID id,
        boolean available,
        String title,
        String city,
        String district,
        BigDecimal price,
        RentalType rentalType,
        String coverUrl
) {
    public static AttachedListing from(Listing listing) {
        if (listing == null) {
            return null;
        }
        if (!listing.isVisibleToEveryone()) {
            return new AttachedListing(listing.getId(), false, null, null, null, null, null, null);
        }
        return new AttachedListing(
                listing.getId(), true, listing.getTitle(), listing.getCity(), listing.getDistrict(),
                listing.getPrice(), listing.getRentalType(),
                listing.getImages().isEmpty() ? null : ListingImageResponse.from(listing.getImages().get(0)).url());
    }
}
