package com.darbikhir.place.service;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.common.geo.Place;
import com.darbikhir.common.geo.PlaceDirectory;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.text.SearchText;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;
import com.darbikhir.place.dto.PlaceSearchRequest;
import com.darbikhir.place.dto.PlaceSearchResponse;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * Finds a real place of Morocco by its name: first the cities and districts known by the application,
 * then the places of the map service. Not transactional, so a slow service never holds a database connection.
 * The text and the position of the member are never logged.
 */
@Service
public class PlaceSearchService {

    private static final Logger log = LoggerFactory.getLogger(PlaceSearchService.class);
    private static final GeoPoint CASABLANCA = new GeoPoint(33.57, -7.59);
    private static final int MAX_ZONES = 3;
    private static final int MAX_PLACES = 10;
    private static final int MAX_CACHED = 2_000;
    private static final Duration CACHE_DURATION = Duration.ofDays(1);
    /** The two platforms of a stop, or the pieces of a street, are one place for a member. */
    private static final double SAME_PLACE_METERS = 400;
    private static final double SAME_STREET_METERS = 2_000;
    private static final double SAME_ZONE_METERS = 6_000;
    private static final int MAX_SHORT_NAME = 6;
    /** Below, what remains is a common word, not a name. */
    private static final int MIN_SHORTER_LENGTH = 4;

    private final PlaceProvider provider;
    private final PlaceDirectory directory;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;
    private final Map<CacheKey, CachedPlaces> cache = Collections.synchronizedMap(
            new LinkedHashMap<>(64, 0.75f, true) {
                @Override
                protected boolean removeEldestEntry(Map.Entry<CacheKey, CachedPlaces> eldest) {
                    return size() > MAX_CACHED;
                }
            });

    public PlaceSearchService(
            PlaceProvider provider,
            PlaceDirectory directory,
            UserService userService,
            MemberRateLimiter rateLimiter) {
        this.provider = provider;
        this.directory = directory;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
    }

    public PlaceSearchResponse search(PlaceSearchRequest request, Jwt jwt) {
        rateLimiter.acquire(userService.requireActiveUser(jwt).getId(), MemberAction.PLACE_SEARCH);
        String text = request.q().trim().replaceAll("[\\s,;]+", " ");
        GeoPoint near = request.lat() == null ? CASABLANCA : kilometer(request.lat(), request.lng());
        List<PlaceResponse> zones = directory.search(text, near, MAX_ZONES).stream()
                .map(PlaceSearchService::toResponse).toList();
        if (SearchText.normalize(text).length() < 2) {
            return new PlaceSearchResponse(zones, List.of(), true);
        }
        try {
            Match match = findInMap(text, near, !zones.isEmpty());
            return new PlaceSearchResponse(merge(zones, match.places()), match.ignoredWords(), true);
        } catch (PlaceProviderException ex) {
            log.warn("Place search without the map service: {}", ex.getMessage());
            return new PlaceSearchResponse(zones, List.of(), false);
        }
    }

    /**
     * The service needs every word. When nothing has them all, one word is left out: the last one, which may
     * be unfinished, or else the first one. The member is told which word it was.
     */
    private Match findInMap(String text, GeoPoint near, boolean hasZone) {
        List<PlaceResponse> places = withoutLookalikes(text, fetch(text, near));
        List<String> words = List.of(text.split(" "));
        if (!places.isEmpty()) {
            return new Match(places, unknownNumber(words, places));
        }
        if (words.size() < 2 || hasZone) {
            return new Match(List.of(), List.of());
        }
        int last = words.size() - 1;
        for (int ignored : new int[]{last, 0}) {
            List<String> kept = new ArrayList<>(words);
            String word = kept.remove(ignored);
            String shorter = String.join(" ", kept);
            if (shorter.length() < MIN_SHORTER_LENGTH) {
                continue;
            }
            places = withoutLookalikes(shorter, fetch(shorter, near));
            if (!places.isEmpty()) {
                return new Match(places, List.of(word));
            }
        }
        return new Match(List.of(), List.of());
    }

    /** Few buildings have a number in OpenStreetMap: the street alone must not look like the exact address. */
    private static List<String> unknownNumber(List<String> words, List<PlaceResponse> places) {
        String number = words.getFirst();
        if (words.size() < 2 || !number.matches("\\d{1,4}")) {
            return List.of();
        }
        // The number of another street does not count, but "2 mars" is the name of a boulevard.
        Set<String> expected = new HashSet<>(wordsOf(String.join(" ", words)));
        expected.retainAll(wordsOf(places.getFirst()));
        expected.add(number);
        return places.stream().anyMatch(place -> wordsOf(place).containsAll(expected)) ? List.of() : List.of(number);
    }

    /**
     * The service accepts one wrong letter. In a short name such as "NARSA", that is often another name:
     * once the exact one is found, the others only get in the way.
     */
    private static List<PlaceResponse> withoutLookalikes(String text, List<PlaceResponse> places) {
        String wanted = SearchText.normalize(text);
        if (wanted.contains(" ") || wanted.length() > MAX_SHORT_NAME) {
            return places;
        }
        List<PlaceResponse> exact = places.stream()
                .filter(place -> wordsOf(place).stream().anyMatch(word -> word.startsWith(wanted))).toList();
        return exact.isEmpty() ? places : exact;
    }

    private static Set<String> wordsOf(PlaceResponse place) {
        return wordsOf(place.name() + " " + place.address());
    }

    private static Set<String> wordsOf(String text) {
        return Arrays.stream(SearchText.normalize(text).split(" ")).collect(Collectors.toSet());
    }

    private List<PlaceResponse> fetch(String text, GeoPoint near) {
        CacheKey key = new CacheKey(SearchText.normalize(text), near);
        CachedPlaces cached = cache.get(key);
        if (cached != null && cached.expiresAt().isAfter(Instant.now())) {
            return cached.places();
        }
        List<PlaceResponse> places = List.copyOf(provider.search(text, near));
        cache.put(key, new CachedPlaces(places, Instant.now().plus(CACHE_DURATION)));
        return places;
    }

    private static List<PlaceResponse> merge(List<PlaceResponse> zones, List<PlaceResponse> places) {
        List<PlaceResponse> merged = new ArrayList<>(zones);
        for (PlaceResponse place : places) {
            if (merged.size() >= MAX_PLACES) {
                break;
            }
            if (merged.stream().noneMatch(shown -> isSame(shown, place))) {
                merged.add(place);
            }
        }
        return List.copyOf(merged);
    }

    private static boolean isSame(PlaceResponse shown, PlaceResponse place) {
        if (!SearchText.normalize(shown.name()).equals(SearchText.normalize(place.name()))) {
            return false;
        }
        boolean isArea = place.kind() == PlaceKind.CITY || place.kind() == PlaceKind.DISTRICT;
        boolean isKnown = shown.zoneKey() != null;
        if (place.kind() == PlaceKind.STREET && shown.kind() == PlaceKind.STREET
                && shown.address().equals(place.address())) {
            return true;
        }
        double limit = isKnown && isArea ? SAME_ZONE_METERS
                // The tram stop in front of a known place keeps its own line.
                : isKnown && place.kind() != PlaceKind.STATION ? SAME_PLACE_METERS
                : shown.kind() != place.kind() ? 0
                : place.kind() == PlaceKind.STREET || isArea ? SAME_STREET_METERS : SAME_PLACE_METERS;
        return new GeoPoint(shown.lat(), shown.lng()).distanceTo(new GeoPoint(place.lat(), place.lng())) < limit;
    }

    private static PlaceResponse toResponse(Place zone) {
        PlaceKind kind = switch (zone.kind()) {
            case CITY -> PlaceKind.CITY;
            case DISTRICT -> PlaceKind.DISTRICT;
            case LANDMARK -> PlaceKind.LANDMARK;
        };
        return new PlaceResponse(
                zone.name(), kind, zone.kind() == Place.Kind.CITY ? "" : zone.city(),
                zone.center().latitude(), zone.center().longitude(), zone.key());
    }

    /** About one kilometer: enough to prefer the close places, without giving the position to the service. */
    private static GeoPoint kilometer(double latitude, double longitude) {
        return new GeoPoint(Math.round(latitude * 100) / 100.0, Math.round(longitude * 100) / 100.0);
    }

    private record Match(List<PlaceResponse> places, List<String> ignoredWords) {
    }

    private record CacheKey(String text, GeoPoint near) {
    }

    private record CachedPlaces(List<PlaceResponse> places, Instant expiresAt) {
    }
}
