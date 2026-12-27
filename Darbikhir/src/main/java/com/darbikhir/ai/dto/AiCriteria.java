package com.darbikhir.ai.dto;

import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.dto.ListingSort;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;

/** Structured filters understood from the user's sentence, returned so they can adjust them. */
public record AiCriteria(
        String q,
        String city,
        BigDecimal minPrice,
        BigDecimal maxPrice,
        PropertyType propertyType,
        RentalType rentalType,
        Integer minBedrooms,
        Boolean furnished,
        LocalDate availableOn,
        List<ListingFeature> features,
        ListingSort sort
) {
    public static AiCriteria from(ListingSearchRequest search) {
        List<ListingFeature> sortedFeatures = search.features() == null
                ? List.of()
                : search.features().stream().sorted().toList();
        return new AiCriteria(
                search.q(),
                search.city(),
                search.minPrice(),
                search.maxPrice(),
                search.propertyType(),
                search.rentalType(),
                search.minBedrooms(),
                search.furnished(),
                search.availableOn(),
                sortedFeatures,
                search.sort() == null ? ListingSort.NEWEST : search.sort()
        );
    }
}
