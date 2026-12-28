package com.darbikhir.explore.dto;

import com.darbikhir.common.geo.GeoBox;
import com.darbikhir.common.geo.GeoPoint;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.AssertTrue;

import java.util.Objects;
import java.util.stream.Stream;

/** Where to look: a point with a radius, or the visible part of the map. The other filters are those of the search. */
public record ExploreAreaRequest(
        Double lat,
        Double lng,
        @Schema(description = "Radius of the zone, from 0.2 to 50 km", defaultValue = "3")
        Double radiusKm,
        Double minLat,
        Double maxLat,
        Double minLng,
        Double maxLng,
        @Schema(description = "Point used for the distances; the center of the area by default")
        Double anchorLat,
        Double anchorLng,
        @Schema(description = "Also return the closest listings around the area", defaultValue = "true")
        Boolean includeNearbyAlternatives
) {
    private static final double DEFAULT_RADIUS_KM = 3;
    private static final double MIN_RADIUS_KM = 0.2;
    private static final double MAX_RADIUS_KM = 50;

    @Schema(hidden = true)
    @AssertTrue(message = "Give either lat and lng, or minLat, maxLat, minLng and maxLng")
    public boolean isAreaComplete() {
        long point = Stream.of(lat, lng).filter(Objects::nonNull).count();
        long box = Stream.of(minLat, maxLat, minLng, maxLng).filter(Objects::nonNull).count();
        return (point == 2 && box == 0) || (point == 0 && box == 4 && radiusKm == null);
    }

    @Schema(hidden = true)
    @AssertTrue(message = "Latitudes must be between -90 and 90, longitudes between -180 and 180")
    public boolean isInsideTheWorld() {
        // Written so that NaN is refused too.
        return Stream.of(lat, minLat, maxLat, anchorLat).filter(Objects::nonNull).allMatch(v -> v >= -90 && v <= 90)
                && Stream.of(lng, minLng, maxLng, anchorLng).filter(Objects::nonNull)
                .allMatch(v -> v >= -180 && v <= 180);
    }

    @Schema(hidden = true)
    @AssertTrue(message = "The minimum latitude and longitude must not exceed the maximum")
    public boolean isBoxOrdered() {
        return (minLat == null || maxLat == null || !(minLat > maxLat))
                && (minLng == null || maxLng == null || !(minLng > maxLng));
    }

    @Schema(hidden = true)
    @AssertTrue(message = "The radius must be between 0.2 and 50 km")
    public boolean isRadiusValid() {
        return radiusKm == null || (radiusKm >= MIN_RADIUS_KM && radiusKm <= MAX_RADIUS_KM);
    }

    @Schema(hidden = true)
    @AssertTrue(message = "Give both anchorLat and anchorLng, or none")
    public boolean isAnchorComplete() {
        return (anchorLat == null) == (anchorLng == null);
    }

    /** Null when the area is a circle. */
    public GeoBox box() {
        return minLat == null ? null : new GeoBox(minLat, maxLat, minLng, maxLng);
    }

    public GeoPoint center() {
        return lat == null ? box().center() : new GeoPoint(lat, lng);
    }

    public GeoPoint anchor() {
        return anchorLat == null ? center() : new GeoPoint(anchorLat, anchorLng);
    }

    public double radiusMeters() {
        return 1_000 * (radiusKm == null ? DEFAULT_RADIUS_KM : radiusKm);
    }

    public boolean wantsAlternatives() {
        return includeNearbyAlternatives == null || includeNearbyAlternatives;
    }
}
