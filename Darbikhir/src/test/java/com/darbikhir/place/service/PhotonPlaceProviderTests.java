package com.darbikhir.place.service;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.config.AppProperties;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class PhotonPlaceProviderTests {

    private static final GeoPoint CASABLANCA = new GeoPoint(33.57, -7.59);

    private final ObjectMapper objectMapper = new ObjectMapper();
    private final AppProperties properties = new AppProperties();
    private final List<String> queries = new CopyOnWriteArrayList<>();
    private final List<Integer> statuses = new CopyOnWriteArrayList<>();
    private String body = "{\"features\":[]}";
    private long delayMillis;
    private HttpServer server;

    @BeforeEach
    void start() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/api", exchange -> {
            queries.add(exchange.getRequestURI().getRawQuery());
            try {
                Thread.sleep(delayMillis);
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
            }
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(statuses.isEmpty() ? 200 : statuses.removeFirst(), bytes.length);
            exchange.getResponseBody().write(bytes);
            exchange.close();
        });
        server.start();
        properties.getPlaces().setPhotonUrl("http://127.0.0.1:" + server.getAddress().getPort() + "/api/");
    }

    @AfterEach
    void stop() {
        server.stop(0);
    }

    @Test
    void readsThePlacesOfMoroccoOnly() {
        body = """
                {"features":[
                  {"geometry":{"coordinates":[-7.6594,33.541]},"properties":{"countrycode":"MA","osm_key":"amenity",
                   "osm_value":"library","name":"Bayt Al Maarifa","street":"Rue 1","district":"Oasis","city":"Casablanca"}},
                  {"geometry":{"coordinates":[-7.62,33.59]},"properties":{"countrycode":"MA","osm_key":"building",
                   "osm_value":"yes","housenumber":"14","street":"Rue Ibn Batouta","city":"Casablanca"}},
                  {"geometry":{"coordinates":[-5.9,35.9]},"properties":{"countrycode":"ES","osm_key":"place",
                   "osm_value":"city","name":"Tarifa"}},
                  {"geometry":{"coordinates":[-7.6,33.5]},"properties":{"countrycode":"MA","osm_key":"building"}},
                  {"geometry":{},"properties":{"countrycode":"MA","name":"Nulle part"}}
                ]}""";
        assertThat(search("bayt")).containsExactly(
                new PlaceResponse("Bayt Al Maarifa", PlaceKind.LIBRARY, "Rue 1, Oasis, Casablanca", 33.541, -7.6594, null),
                new PlaceResponse("14 Rue Ibn Batouta", PlaceKind.ADDRESS, "Casablanca", 33.59, -7.62, null));
    }

    @Test
    void theTextIsEncodedAndThePositionIsSent() {
        search("café & thé+ {x} المعرفة");
        assertThat(queries.getFirst())
                .contains("q=caf%C3%A9%20%26%20th%C3%A9%2B%20%7Bx%7D%20%D8%A7", "lang=fr", "lat=33.57", "lon=-7.59", "bbox=");
    }

    @Test
    void aBusyServerIsAskedOnceMore() {
        statuses.add(503);
        assertThat(search("gare")).isEmpty();
        assertThat(queries).hasSize(2);

        statuses.addAll(List.of(503, 503));
        assertThatThrownBy(() -> search("gare")).isInstanceOf(PlaceProviderException.class);
        assertThat(queries).hasSize(4);
    }

    @Test
    void aFailureNeverRepeatsTheText() {
        body = "<html>secret</html>";
        assertFailsWithoutText();
        body = "{}";
        assertFailsWithoutText();
        statuses.add(500);
        assertFailsWithoutText();
        server.stop(0);
        assertFailsWithoutText();
        properties.getPlaces().setPhotonUrl("");
        assertFailsWithoutText();
    }

    @Test
    void aSlowServerIsAbandoned() {
        properties.getPlaces().setTimeout(Duration.ofMillis(200));
        delayMillis = 1500;
        long start = System.nanoTime();
        assertFailsWithoutText();
        assertThat(Duration.ofNanos(System.nanoTime() - start)).isLessThan(Duration.ofSeconds(1));
    }

    @ParameterizedTest
    @CsvSource({
            "amenity, university, SCHOOL",
            "amenity, hospital, HEALTH",
            "amenity, townhall, PUBLIC_OFFICE",
            "office, government, PUBLIC_OFFICE",
            "amenity, place_of_worship, WORSHIP",
            "amenity, cafe, FOOD",
            "shop, mall, SHOP",
            "railway, station, STATION",
            "highway, bus_stop, STATION",
            "highway, residential, STREET",
            "tourism, museum, LANDMARK",
            "place, city, CITY",
            "place, suburb, DISTRICT",
            "landuse, residential, DISTRICT",
            "landuse, education, SCHOOL",
            "landuse, cemetery, OTHER",
            "man_made, tower, OTHER",
    })
    void eachPlaceHasItsKind(String key, String value, PlaceKind expected) {
        assertThat(PhotonPlaceProvider.kindOf(objectMapper.createObjectNode()
                .put("osm_key", key).put("osm_value", value))).isEqualTo(expected);
    }

    private void assertFailsWithoutText() {
        assertThatThrownBy(() -> search("secret"))
                .isInstanceOf(PlaceProviderException.class)
                .hasNoCause()
                .hasMessageNotContaining("secret");
    }

    private List<PlaceResponse> search(String text) {
        return new PhotonPlaceProvider(objectMapper, properties).search(text, CASABLANCA);
    }
}
