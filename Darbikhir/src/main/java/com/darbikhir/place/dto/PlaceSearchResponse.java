package com.darbikhir.place.dto;

import io.swagger.v3.oas.annotations.media.Schema;

import java.util.List;

public record PlaceSearchResponse(
        List<PlaceResponse> places,
        @Schema(description = "Words of the search found nowhere: the places only match the others")
        List<String> ignoredWords,
        @Schema(description = "False when the map service did not answer: only the known cities and districts are given")
        boolean isComplete
) {
}
