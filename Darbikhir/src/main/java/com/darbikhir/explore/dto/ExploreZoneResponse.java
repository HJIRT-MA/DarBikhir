package com.darbikhir.explore.dto;

import com.darbikhir.common.geo.Place;

import java.math.BigDecimal;
import java.util.List;

/**
 * A place to move the map to.
 *
 * @param names           normalized names, so that the app can search without accents and offline
 * @param listings        visible listings; null for a landmark, where no listing is placed
 * @param minMonthlyPrice null without a monthly rental
 */
public record ExploreZoneResponse(
        String key,
        String name,
        String city,
        Place.Kind kind,
        double lat,
        double lng,
        List<String> names,
        Long listings,
        BigDecimal minMonthlyPrice
) {
}
