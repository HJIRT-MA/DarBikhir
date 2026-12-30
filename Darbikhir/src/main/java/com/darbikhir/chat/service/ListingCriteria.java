package com.darbikhir.chat.service;

import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.dto.ListingSort;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import com.darbikhir.place.dto.PlaceResponse;

import java.math.BigDecimal;
import java.util.Set;

/**
 * What the member is looking for. It is kept by the server, so the next message only has to say what changes.
 *
 * @param radiusKm    null for the usual distance around this kind of place
 * @param bedrooms    exactly this number
 * @param minBedrooms this number or more
 * @param sort        null for the closest first, or the newest without a place
 */
public record ListingCriteria(
        PlaceResponse place,
        Double radiusKm,
        BigDecimal minPrice,
        BigDecimal maxPrice,
        PropertyType propertyType,
        RentalType rentalType,
        Integer bedrooms,
        Integer minBedrooms,
        Boolean furnished,
        Set<ListingFeature> features,
        ListingSort sort
) {

    static final ListingCriteria NONE =
            new ListingCriteria(null, null, null, null, null, null, null, null, null, Set.of(), null);

    ListingCriteria withPlace(PlaceResponse value, Double radius) {
        return new ListingCriteria(value, radius, minPrice, maxPrice, propertyType, rentalType, bedrooms, minBedrooms,
                furnished, features, sort);
    }

    ListingCriteria withPrices(BigDecimal min, BigDecimal max) {
        return new ListingCriteria(place, radiusKm, min, max, propertyType, rentalType, bedrooms, minBedrooms,
                furnished, features, sort);
    }

    ListingCriteria withPropertyType(PropertyType value) {
        return new ListingCriteria(place, radiusKm, minPrice, maxPrice, value, rentalType, bedrooms, minBedrooms,
                furnished, features, sort);
    }

    ListingCriteria withRentalType(RentalType value) {
        return new ListingCriteria(place, radiusKm, minPrice, maxPrice, propertyType, value, bedrooms, minBedrooms,
                furnished, features, sort);
    }

    ListingCriteria withBedrooms(Integer exactly, Integer atLeast) {
        return new ListingCriteria(place, radiusKm, minPrice, maxPrice, propertyType, rentalType, exactly, atLeast,
                furnished, features, sort);
    }

    ListingCriteria withFurnished(Boolean value) {
        return new ListingCriteria(place, radiusKm, minPrice, maxPrice, propertyType, rentalType, bedrooms,
                minBedrooms, value, features, sort);
    }

    ListingCriteria withFeatures(Set<ListingFeature> value) {
        return new ListingCriteria(place, radiusKm, minPrice, maxPrice, propertyType, rentalType, bedrooms,
                minBedrooms, furnished, Set.copyOf(value), sort);
    }

    ListingCriteria withSort(ListingSort value) {
        return new ListingCriteria(place, radiusKm, minPrice, maxPrice, propertyType, rentalType, bedrooms,
                minBedrooms, furnished, features, value);
    }

    /** The criteria that the ordinary search knows. The place and the exact number of bedrooms are added apart. */
    ListingSearchRequest toSearch() {
        return new ListingSearchRequest(null, null, minPrice, maxPrice, propertyType, rentalType, minBedrooms,
                furnished, null, features, sort, null, null);
    }
}
