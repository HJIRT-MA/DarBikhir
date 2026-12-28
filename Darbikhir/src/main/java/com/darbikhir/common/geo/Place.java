package com.darbikhir.common.geo;

import java.util.List;

/**
 * @param key      stable identifier: "casablanca/maarif", or "casablanca" for the city itself
 * @param names    normalized names that designate this place
 */
public record Place(String key, String name, String city, Kind kind, GeoPoint center, List<String> names) {

    public enum Kind {
        CITY,
        DISTRICT,
        LANDMARK
    }
}
