package com.darbikhir.place.dto;

import io.swagger.v3.oas.annotations.Hidden;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record PlaceSearchRequest(
        @NotNull
        @Size(min = 2, max = 100)
        @Schema(description = "Name or address, in French, Arabic or Latin letters", example = "Morocco Mall")
        String q,
        @DecimalMin("-90") @DecimalMax("90")
        @Schema(description = "Places close to this point come first")
        Double lat,
        @DecimalMin("-180") @DecimalMax("180")
        Double lng
) {
    @Hidden
    @AssertTrue(message = "Give both lat and lng, or neither")
    public boolean isPointComplete() {
        return (lat == null) == (lng == null);
    }
}
