package com.darbikhir.listing.dto;

import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.Set;

/** The status is deliberately absent: it only changes through the publish and archive endpoints. */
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

        @Schema(description = "Place chosen on the map by the owner; only kept to about 100 m")
        @NotNull(message = "Choose the place on the map")
        @DecimalMin(value = "-90", message = "Latitude must be between -90 and 90")
        @DecimalMax(value = "90", message = "Latitude must be between -90 and 90")
        Double latitude,

        @NotNull(message = "Choose the place on the map")
        @DecimalMin(value = "-180", message = "Longitude must be between -180 and 180")
        @DecimalMax(value = "180", message = "Longitude must be between -180 and 180")
        Double longitude,

        @NotNull(message = "Price is required")
        @DecimalMin(value = "1.00", message = "Price must be at least 1.00")
        @Digits(integer = 10, fraction = 2, message = "Price must have at most 10 digits and 2 decimals")
        BigDecimal price,

        @NotNull(message = "Property type is required")
        PropertyType propertyType,

        @NotNull(message = "Rental type is required")
        RentalType rentalType,

        @NotNull(message = "Bedrooms count is required")
        @Min(value = 0, message = "Bedrooms cannot be negative")
        @Max(value = 50, message = "Bedrooms must not exceed 50")
        Integer bedrooms,

        @NotNull(message = "Bathrooms count is required")
        @Min(value = 0, message = "Bathrooms cannot be negative")
        @Max(value = 50, message = "Bathrooms must not exceed 50")
        Integer bathrooms,

        @NotNull(message = "Area is required")
        @Min(value = 1, message = "Area must be greater than 0")
        @Max(value = 100000, message = "Area must not exceed 100000")
        Integer area,

        @NotNull(message = "Furnished flag is required")
        Boolean furnished,

        LocalDate availableFrom,

        Set<@NotNull(message = "Feature must not be null") ListingFeature> features
) {
}
