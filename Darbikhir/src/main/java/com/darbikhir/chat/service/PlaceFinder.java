package com.darbikhir.chat.service;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.common.geo.Place;
import com.darbikhir.common.geo.PlaceDirectory;
import com.darbikhir.common.text.SearchText;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;
import com.darbikhir.place.dto.PlaceSearchRequest;
import com.darbikhir.place.dto.PlaceSearchResponse;
import com.darbikhir.place.service.PlaceSearchService;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Optional;

/** Turns the name given by the model into a real place: ours when the name is known, or else one of the map. */
@Component
class PlaceFinder {

    private static final int MIN_LENGTH = 2;
    private static final int MAX_LENGTH = 100;

    private final PlaceDirectory directory;
    private final PlaceSearchService placeSearch;

    PlaceFinder(PlaceDirectory directory, PlaceSearchService placeSearch) {
        this.directory = directory;
        this.placeSearch = placeSearch;
    }

    /** @param near the places close to this one come first; may be null */
    PlaceSearchResponse find(String name, PlaceResponse near, Jwt jwt) {
        String text = SearchText.normalize(name.replaceAll("[,;()]", " "));
        if (text.length() < MIN_LENGTH) {
            return new PlaceSearchResponse(List.of(), List.of(), true);
        }
        Optional<Place> known = known(text, near);
        if (known.isPresent()) {
            return new PlaceSearchResponse(List.of(toResponse(known.get())), List.of(), true);
        }
        return placeSearch.search(new PlaceSearchRequest(
                text.substring(0, Math.min(MAX_LENGTH, text.length())),
                near == null ? null : near.lat(), near == null ? null : near.lng()), jwt);
    }

    /** "maarif", or "maarif casablanca" with the city on either side. */
    private Optional<Place> known(String text, PlaceResponse near) {
        List<Place> sameName = directory.all().stream().filter(place -> place.names().contains(text)).toList();
        if (!sameName.isEmpty()) {
            return near == null ? Optional.of(sameName.getFirst()) : sameName.stream().min((a, b) ->
                    Double.compare(distance(a, near), distance(b, near)));
        }
        String words = " " + text + " ";
        return directory.all().stream()
                .filter(place -> place.kind() == Place.Kind.CITY)
                .flatMap(city -> city.names().stream()
                        .filter(cityName -> words.contains(" " + cityName + " "))
                        .map(cityName -> words.replace(" " + cityName + " ", " ").trim())
                        .flatMap(rest -> directory.all().stream()
                                .filter(place -> place.city().equals(city.city()) && place.names().contains(rest))))
                .findFirst();
    }

    private static double distance(Place place, PlaceResponse near) {
        return place.center().distanceTo(new GeoPoint(near.lat(), near.lng()));
    }

    private static PlaceResponse toResponse(Place place) {
        PlaceKind kind = switch (place.kind()) {
            case CITY -> PlaceKind.CITY;
            case DISTRICT -> PlaceKind.DISTRICT;
            case LANDMARK -> PlaceKind.LANDMARK;
        };
        return new PlaceResponse(place.name(), kind, kind == PlaceKind.CITY ? "" : place.city(),
                place.center().latitude(), place.center().longitude(), place.key());
    }
}
