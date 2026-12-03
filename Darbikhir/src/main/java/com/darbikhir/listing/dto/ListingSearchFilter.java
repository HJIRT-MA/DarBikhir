package com.darbikhir.listing.dto;

import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;

import java.math.BigDecimal;

public record ListingSearchFilter(
        String city,
        String district,
        BigDecimal minPrice,
        BigDecimal maxPrice,
        PropertyType propertyType,
        RentalType rentalType,
        Integer bedrooms,
        Boolean furnished,
        Boolean available
) {
}
