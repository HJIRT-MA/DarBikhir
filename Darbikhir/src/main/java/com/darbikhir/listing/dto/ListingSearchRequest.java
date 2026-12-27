package com.darbikhir.listing.dto;

import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.format.annotation.DateTimeFormat;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.Set;

/** Query parameters of the public search. Every criterion is optional and they are combined with AND. */
public record ListingSearchRequest(
        @Schema(description = "Words searched in the title, city and district; accents are ignored")
        @Size(max = 100, message = "Search text must not exceed 100 characters")
        String q,
        @Size(max = 100, message = "City must not exceed 100 characters")
        String city,
        @DecimalMin(value = "0", message = "Minimum price cannot be negative")
        BigDecimal minPrice,
        @DecimalMin(value = "0", message = "Maximum price cannot be negative")
        BigDecimal maxPrice,
        PropertyType propertyType,
        RentalType rentalType,
        @Min(value = 0, message = "Bedrooms cannot be negative")
        Integer minBedrooms,
        Boolean furnished,
        @Schema(description = "Keeps the listings available on this date")
        @DateTimeFormat(iso = DateTimeFormat.ISO.DATE)
        LocalDate availableOn,
        @Schema(description = "The listing must have all of these features")
        Set<ListingFeature> features,
        ListingSort sort,
        @Min(value = 0, message = "Page cannot be negative")
        Integer page,
        @Min(value = 1, message = "Page size must be at least 1")
        @Max(value = 50, message = "Page size must not exceed 50")
        Integer size
) {
    @Schema(hidden = true)
    @AssertTrue(message = "Minimum price must not exceed maximum price")
    public boolean isPriceRangeValid() {
        return minPrice == null || maxPrice == null || minPrice.compareTo(maxPrice) <= 0;
    }

    public ListingSearchRequest withText(String text) {
        return new ListingSearchRequest(text, city, minPrice, maxPrice, propertyType, rentalType, minBedrooms,
                furnished, availableOn, features, sort, page, size);
    }

    public Pageable toPageable() {
        return PageRequest.of(
                page == null ? 0 : page,
                size == null ? 20 : size,
                (sort == null ? ListingSort.NEWEST : sort).toSort());
    }
}
