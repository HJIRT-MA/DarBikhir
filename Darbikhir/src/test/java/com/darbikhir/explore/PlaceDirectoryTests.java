package com.darbikhir.explore;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.common.geo.Place;
import com.darbikhir.common.geo.PlaceDirectory;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import java.util.HashSet;
import java.util.Random;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

class PlaceDirectoryTests {

    private final PlaceDirectory places = new PlaceDirectory();

    @ParameterizedTest
    @CsvSource({
            "Casablanca, Maârif, casablanca/maarif",
            "casa, MAARIF, casablanca/maarif",
            "'Casablanca ', 'Maârif, près du marché', casablanca/maarif",
            "Casablanca, Lissassfa, casablanca/lissasfa",
            "Casablanca, Quartier Anfa Supérieur, casablanca/anfa superieur",
            "Casablanca, Hay Mohammedi, casablanca/hay mohammadi",
            "الدار البيضاء, المعاريف, casablanca/maarif",
            "Fès, Médina, fes/medina",
            "Rabat, Agdal, rabat/agdal",
            "Marrakech, Agdal, marrakech/agdal",
            // A landmark is not a district, and an unknown district falls back to the city.
            "Casablanca, Twin Center, casablanca",
            "Casablanca, Un quartier inconnu, casablanca",
            "Settat, Centre, settat",
    })
    void findsThePlaceOfAListing(String city, String district, String expectedKey) {
        assertThat(places.locate(city, district)).map(Place::key).contains(expectedKey);
    }

    @Test
    void anUnknownCityHasNoPlace() {
        assertThat(places.locate("Paris", "Maârif")).isEmpty();
        assertThat(places.locate("", null)).isEmpty();
    }

    @Test
    void namesTheClosestPlaceToAPoint() {
        assertThat(places.nearest(new GeoPoint(33.5838, -7.6360))).map(Place::name).contains("Maârif");
        assertThat(places.nearest(new GeoPoint(33.45, -7.65))).map(Place::name).contains("Casablanca");
        assertThat(places.nearest(new GeoPoint(48.85, 2.35))).isEmpty();
    }

    @ParameterizedTest
    @CsvSource({
            "hay hassani, casablanca/hay hassani",
            "hay hasani, casablanca/hay hassani",
            "HAY HASSNAI, casablanca/hay hassani",
            "الحي الحسني, casablanca/hay hassani",
            "maar, casablanca/maarif",
            "casablnca, casablanca",
            // The same name in several cities: the closest one first.
            "agdal, rabat/agdal",
            "emsi ornagers, casablanca/emsi les orangers",
    })
    void searchesAPlaceDespiteAMistake(String text, String expectedKey) {
        assertThat(places.search(text, new GeoPoint(33.99, -6.85), 3)).first()
                .extracting(Place::key).isEqualTo(expectedKey);
    }

    @Test
    void aShortOrUnknownTextFindsNoPlace() {
        GeoPoint near = new GeoPoint(33.57, -7.59);
        assertThat(places.search("a", near, 3)).isEmpty();
        assertThat(places.search("ensias", near, 3)).isEmpty();
        assertThat(places.search("ecole primaire", near, 3)).isEmpty();
        assertThat(places.search("agdal", near, 1)).hasSize(1);
    }

    @Test
    void everyPlaceIsInMoroccoWithItsOwnNames() {
        Set<String> keys = new HashSet<>();
        Set<String> names = new HashSet<>();
        for (Place place : places.all()) {
            assertThat(keys.add(place.key())).as(place.key()).isTrue();
            assertThat(place.center().latitude()).as(place.key()).isBetween(30.0, 36.0);
            assertThat(place.center().longitude()).as(place.key()).isBetween(-10.0, -1.0);
            for (String name : place.names()) {
                assertThat(names.add(place.city() + "/" + place.kind() + "/" + name)).as(place.key() + " " + name).isTrue();
            }
            Place city = places.locate(place.city(), null).orElseThrow();
            assertThat(city.center().distanceTo(place.center())).as(place.key()).isLessThan(15_000);
        }
    }

    @Test
    void distancesAndBoxesAgree() {
        GeoPoint casablanca = new GeoPoint(33.5731, -7.5898);
        assertThat(casablanca.distanceTo(new GeoPoint(34.0209, -6.8416))).isCloseTo(85_500, within(1_500.0));
        assertThat(casablanca.distanceTo(casablanca)).isZero();

        Random random = new Random(1);
        for (int i = 0; i < 200; i++) {
            GeoPoint point = casablanca.scattered(500, random);
            assertThat(casablanca.distanceTo(point)).isLessThanOrEqualTo(501);
            assertThat(point.latitude()).isBetween(
                    casablanca.boxAround(501).minLatitude(), casablanca.boxAround(501).maxLatitude());
            assertThat(point.longitude()).isBetween(
                    casablanca.boxAround(501).minLongitude(), casablanca.boxAround(501).maxLongitude());
        }
    }
}
