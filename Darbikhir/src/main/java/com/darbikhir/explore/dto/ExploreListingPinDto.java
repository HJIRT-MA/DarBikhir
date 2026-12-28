package com.darbikhir.explore.dto;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.listing.dto.ListingImageResponse;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import com.darbikhir.user.entity.User;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * Public preview of a listing on the map. The owner only appears as a verified semsar, by the id of their
 * public page: no name, contact detail, address, document or moderation note.
 *
 * @param lat              approximate, see ListingPositions
 * @param isDistrictKnown  false when the listing could only be placed in its city
 * @param semsarPublicId   null when the owner is not a verified semsar
 * @param isFavorited      null for a visitor
 */
public record ExploreListingPinDto(
        UUID id,
        String title,
        double lat,
        double lng,
        boolean isDistrictKnown,
        String city,
        String district,
        BigDecimal price,
        String currency,
        RentalPeriod rentalPeriod,
        PropertyType propertyType,
        RentalType rentalType,
        int bedrooms,
        int area,
        boolean furnished,
        String thumbnailUrl,
        long distanceMeters,
        boolean isVerifiedSemsar,
        UUID semsarPublicId,
        boolean isPrimaryMatch,
        boolean isMine,
        Boolean isFavorited
) {
    private static final double POSITION_DECIMALS = 10_000;

    public enum RentalPeriod {
        MONTH,
        NIGHT
    }

    public static ExploreListingPinDto from(
            Listing listing, GeoPoint anchor, boolean districtKnown, boolean primaryMatch, UUID viewerId,
            Boolean favorite) {
        GeoPoint position = listing.getPosition();
        User owner = listing.getOwner();
        return new ExploreListingPinDto(
                listing.getId(),
                listing.getTitle(),
                rounded(position.latitude()),
                rounded(position.longitude()),
                districtKnown,
                listing.getCity(),
                listing.getDistrict(),
                listing.getPrice(),
                "MAD",
                listing.getRentalType() == RentalType.SHORT_TERM ? RentalPeriod.NIGHT : RentalPeriod.MONTH,
                listing.getPropertyType(),
                listing.getRentalType(),
                listing.getBedrooms(),
                listing.getArea(),
                listing.isFurnished(),
                listing.getImages().stream().findFirst()
                        .map(image -> ListingImageResponse.from(image).url()).orElse(null),
                Math.round(anchor.distanceTo(position)),
                owner.isVerifiedSemsar(),
                owner.isVerifiedSemsar() ? owner.getId() : null,
                primaryMatch,
                listing.isOwnedBy(viewerId),
                favorite);
    }

    private static double rounded(double degrees) {
        return Math.round(degrees * POSITION_DECIMALS) / POSITION_DECIMALS;
    }
}
