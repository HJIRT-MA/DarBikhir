package com.darbikhir.listing.dto;

import com.darbikhir.listing.entity.ListingStatus;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;

public record ListingRequest(
        @NotBlank(message = "Title is required")
        @Size(min = 5, max = 180, message = "Title must be between 5 and 180 characters")
        String title,

        @NotBlank(message = "Description is required")
        @Size(min = 10, max = 5000, message = "Description must be between 10 and 5000 characters")
        String description,

        @NotBlank(message = "City is required")
        @Size(max = 100, message = "City must not exceed 100 characters")
        String city,

        @NotBlank(message = "District is required")
        @Size(max = 120, message = "District must not exceed 120 characters")
        String district,

        @Size(max = 255, message = "Address must not exceed 255 characters")
        String address,

        @NotNull(message = "Price is required")
        @DecimalMin(value = "1.00", message = "Price must be at least 1.00")
        BigDecimal price,

        @Size(max = 8, message = "Currency must not exceed 8 characters")
        String currency,

        @NotNull(message = "Property type is required")
        PropertyType propertyType,

        @NotNull(message = "Rental type is required")
        RentalType rentalType,

        @NotNull(message = "Bedrooms count is required")
        @Min(value = 0, message = "Bedrooms cannot be negative")
        Integer bedrooms,

        @NotNull(message = "Bathrooms count is required")
        @Min(value = 0, message = "Bathrooms cannot be negative")
        Integer bathrooms,

        @NotNull(message = "Area is required")
        @Positive(message = "Area must be greater than 0")
        Double area,

        @NotNull(message = "Furnished flag is required")
        Boolean furnished,

        Boolean available,

        ListingStatus status
) {
}
