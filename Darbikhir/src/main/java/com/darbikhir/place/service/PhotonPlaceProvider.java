package com.darbikhir.place.service;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.config.AppProperties;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.util.UriComponentsBuilder;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.Set;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/**
 * Searches OpenStreetMap with Photon (Apache 2.0): the public server by default, or one of our own.
 * The public server slows down heavy users, so few requests leave at the same time.
 */
@Component
public class PhotonPlaceProvider implements PlaceProvider {

    /** West, south, east, north. It also holds parts of the neighbours, removed by country code. */
    private static final String MOROCCO = "-17.2,20.7,-0.9,36.0";
    /** Morocco and the Sahara, as OpenStreetMap names them. */
    private static final Set<String> COUNTRIES = Set.of("MA", "EH");
    private static final int REQUESTED = 20;
    private static final int MAX_SIMULTANEOUS = 2;
    private static final Duration PAUSE_BEFORE_RETRY = Duration.ofMillis(600);

    private final ObjectMapper objectMapper;
    private final AppProperties.Places settings;
    private final HttpClient httpClient;
    private final Semaphore slots = new Semaphore(MAX_SIMULTANEOUS, true);

    public PhotonPlaceProvider(ObjectMapper objectMapper, AppProperties properties) {
        this.objectMapper = objectMapper;
        this.settings = properties.getPlaces();
        this.httpClient = HttpClient.newBuilder().connectTimeout(settings.getTimeout()).build();
    }

    @Override
    public List<PlaceResponse> search(String text, GeoPoint near) {
        if (!StringUtils.hasText(settings.getPhotonUrl())) {
            throw new PlaceProviderException("No place service is configured");
        }
        URI uri = UriComponentsBuilder.fromUriString(settings.getPhotonUrl().trim())
                .queryParam("q", "{q}")
                .queryParam("lang", "fr")
                .queryParam("limit", REQUESTED)
                .queryParam("bbox", MOROCCO)
                .queryParam("lat", near.latitude())
                .queryParam("lon", near.longitude())
                .queryParam("zoom", 12)
                // A template variable is fully encoded, "&" and "+" included.
                .encode()
                .buildAndExpand(text)
                .toUri();
        long deadline = System.nanoTime() + settings.getTimeout().toNanos();
        boolean hasSlot = false;
        try {
            hasSlot = slots.tryAcquire(settings.getTimeout().toMillis(), TimeUnit.MILLISECONDS);
            if (!hasSlot) {
                throw new PlaceProviderException("Too many searches are waiting");
            }
            HttpResponse<String> response = send(uri, deadline);
            if (response.statusCode() == 503 || response.statusCode() == 429) {
                Thread.sleep(PAUSE_BEFORE_RETRY);
                response = send(uri, deadline);
            }
            if (response.statusCode() != 200) {
                throw new PlaceProviderException("The place service answered " + response.statusCode());
            }
            return read(response.body());
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new PlaceProviderException("Interrupted");
        } finally {
            if (hasSlot) {
                slots.release();
            }
        }
    }

    /** The deadline covers the whole answer, not only its first byte. */
    private HttpResponse<String> send(URI uri, long deadline) throws InterruptedException {
        long remaining = deadline - System.nanoTime();
        if (remaining <= 0) {
            throw new PlaceProviderException("The place service is too slow");
        }
        CompletableFuture<HttpResponse<String>> answer = httpClient.sendAsync(
                HttpRequest.newBuilder(uri).header("Accept", "application/json").build(),
                HttpResponse.BodyHandlers.ofString());
        try {
            return answer.get(remaining, TimeUnit.NANOSECONDS);
        } catch (TimeoutException ex) {
            throw new PlaceProviderException("The place service is too slow");
        } catch (ExecutionException ex) {
            // The cause may repeat the address, which holds the text of the member.
            throw new PlaceProviderException("The place service is unreachable: "
                    + ex.getCause().getClass().getSimpleName());
        } finally {
            answer.cancel(true);
        }
    }

    private List<PlaceResponse> read(String body) {
        JsonNode features;
        try {
            features = objectMapper.readTree(body).path("features");
        } catch (RuntimeException ex) {
            throw new PlaceProviderException("The place service gave an unreadable answer");
        }
        if (!features.isArray()) {
            throw new PlaceProviderException("The place service gave an unexpected answer");
        }
        List<PlaceResponse> places = new ArrayList<>();
        for (JsonNode feature : features) {
            PlaceResponse place = toPlace(feature);
            if (place != null) {
                places.add(place);
            }
        }
        return places;
    }

    private static PlaceResponse toPlace(JsonNode feature) {
        JsonNode properties = feature.path("properties");
        JsonNode coordinates = feature.path("geometry").path("coordinates");
        if (!COUNTRIES.contains(text(properties, "countrycode"))
                || !coordinates.path(0).isNumber() || !coordinates.path(1).isNumber()) {
            return null;
        }
        String number = text(properties, "housenumber");
        String street = text(properties, "street");
        String streetAddress = street == null ? null : number == null ? street : number + " " + street;
        String name = text(properties, "name");
        PlaceKind kind = kindOf(properties);
        if (name == null) {
            if (streetAddress == null) {
                return null;
            }
            name = streetAddress;
            kind = number == null ? PlaceKind.STREET : PlaceKind.ADDRESS;
        }
        String shownName = name;
        String address = Stream.of(streetAddress, text(properties, "district"), text(properties, "city"),
                        text(properties, "city") == null ? text(properties, "county") : null)
                .filter(Objects::nonNull)
                .filter(part -> !part.equals(shownName))
                .distinct()
                .collect(Collectors.joining(", "));
        return new PlaceResponse(
                name, kind, address, coordinates.path(1).asDouble(), coordinates.path(0).asDouble(), null);
    }

    static PlaceKind kindOf(JsonNode properties) {
        String key = Objects.requireNonNullElse(text(properties, "osm_key"), "");
        String value = Objects.requireNonNullElse(text(properties, "osm_value"), "");
        return switch (key) {
            case "landuse" -> switch (value) {
                case "residential" -> PlaceKind.DISTRICT;
                case "education" -> PlaceKind.SCHOOL;
                case "retail", "commercial" -> PlaceKind.SHOP;
                case "railway" -> PlaceKind.STATION;
                default -> PlaceKind.OTHER;
            };
            case "place", "boundary" -> switch (value) {
                case "city", "town", "village", "municipality" -> PlaceKind.CITY;
                default -> "city".equals(text(properties, "type")) ? PlaceKind.CITY : PlaceKind.DISTRICT;
            };
            case "highway" -> switch (value) {
                case "bus_stop", "platform" -> PlaceKind.STATION;
                default -> PlaceKind.STREET;
            };
            case "railway", "public_transport", "aeroway" -> PlaceKind.STATION;
            case "shop" -> PlaceKind.SHOP;
            case "healthcare" -> PlaceKind.HEALTH;
            case "tourism", "historic", "leisure", "natural" -> PlaceKind.LANDMARK;
            case "office" -> switch (value) {
                case "government", "diplomatic" -> PlaceKind.PUBLIC_OFFICE;
                case "educational_institution" -> PlaceKind.SCHOOL;
                default -> PlaceKind.OTHER;
            };
            case "amenity" -> switch (value) {
                case "school", "kindergarten", "college", "university", "language_school" -> PlaceKind.SCHOOL;
                case "library" -> PlaceKind.LIBRARY;
                case "hospital", "clinic", "doctors", "dentist", "pharmacy" -> PlaceKind.HEALTH;
                case "townhall", "courthouse", "police", "post_office", "fire_station", "public_building" ->
                        PlaceKind.PUBLIC_OFFICE;
                case "marketplace" -> PlaceKind.SHOP;
                case "bus_station", "taxi", "ferry_terminal" -> PlaceKind.STATION;
                case "place_of_worship" -> PlaceKind.WORSHIP;
                case "restaurant", "cafe", "fast_food", "food_court" -> PlaceKind.FOOD;
                case "theatre", "cinema", "arts_centre" -> PlaceKind.LANDMARK;
                default -> PlaceKind.OTHER;
            };
            default -> PlaceKind.OTHER;
        };
    }

    private static String text(JsonNode node, String field) {
        JsonNode value = node.path(field);
        return value.isString() && !value.asString().isBlank() ? value.asString().trim() : null;
    }
}
