package com.darbikhir.place.dto;

import io.swagger.v3.oas.annotations.media.Schema;

/**
 * A place where the map can go.
 *
 * @param address what tells it apart from another place of the same name, or an empty text
 */
public record PlaceResponse(
        String name,
        PlaceKind kind,
        String address,
        double lat,
        double lng,
        @Schema(description = "Key of /listings/explore/zones, for a city or a district known by the application")
        String zoneKey
) {
}
