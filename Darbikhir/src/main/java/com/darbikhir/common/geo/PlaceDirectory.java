package com.darbikhir.common.geo;

import com.darbikhir.common.text.SearchText;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.stream.Stream;

/** The cities and districts of {@code geo/places.txt}. It replaces a geocoding service: no key, no network. */
@Component
public class PlaceDirectory {

    private static final String FILE = "geo/places.txt";
    private static final double NEAREST_DISTRICT_METERS = 3_000;
    private static final double NEAREST_CITY_METERS = 40_000;
    private static final int NOT_FOUND = Integer.MAX_VALUE;

    private final List<Place> places;

    public PlaceDirectory() {
        try {
            this.places = read(new ClassPathResource(FILE).getContentAsString(StandardCharsets.UTF_8));
        } catch (IOException ex) {
            throw new UncheckedIOException("Cannot read " + FILE, ex);
        }
    }

    public List<Place> all() {
        return places;
    }

    /** The district of a listing, or its city when the district is unknown, or nothing when the city is too. */
    public Optional<Place> locate(String city, String district) {
        String cityName = SearchText.normalize(city);
        return ofKind(Place.Kind.CITY)
                .filter(place -> place.names().contains(cityName))
                .findFirst()
                .map(found -> findDistrict(found.city(), district).orElse(found));
    }

    /** Name shown for a point of the map: the closest district or landmark, or else the city. */
    public Optional<Place> nearest(GeoPoint point) {
        return closest(places.stream().filter(place -> place.kind() != Place.Kind.CITY), point, NEAREST_DISTRICT_METERS)
                .or(() -> closest(ofKind(Place.Kind.CITY), point, NEAREST_CITY_METERS));
    }

    /**
     * Places whose name starts with the text, or is close to it despite a typing mistake.
     * The closest name comes first, then the closest place.
     */
    public List<Place> search(String text, GeoPoint near, int limit) {
        String wanted = SearchText.normalize(text);
        if (wanted.length() < 2) {
            return List.of();
        }
        record Found(Place place, int mistakes) {
        }
        return places.stream()
                .map(place -> new Found(place, place.names().stream()
                        .mapToInt(name -> mistakes(wanted, name)).min().orElse(NOT_FOUND)))
                .filter(found -> found.mistakes() < NOT_FOUND)
                .sorted(Comparator.comparingInt(Found::mistakes)
                        .thenComparingDouble(found -> found.place().center().distanceTo(near)))
                .limit(limit)
                .map(Found::place)
                .toList();
    }

    /** 0 for the same name, 1 for its start, more for each wrong letter. A short text must be exact. */
    private static int mistakes(String wanted, String name) {
        if (name.equals(wanted)) {
            return 0;
        }
        if (name.startsWith(wanted)) {
            return 1;
        }
        int allowed = wanted.length() < 5 ? 0 : wanted.length() < 9 ? 1 : 2;
        if (allowed == 0) {
            return NOT_FOUND;
        }
        int wrong = editDistance(wanted, name);
        return wrong <= allowed ? 1 + wrong : NOT_FOUND;
    }

    /** Letters to add, remove, replace or swap with the next one to go from one word to the other. */
    private static int editDistance(String a, String b) {
        int[][] cost = new int[a.length() + 1][b.length() + 1];
        for (int i = 0; i <= a.length(); i++) {
            for (int j = 0; j <= b.length(); j++) {
                if (i == 0 || j == 0) {
                    cost[i][j] = i + j;
                    continue;
                }
                int replaced = cost[i - 1][j - 1] + (a.charAt(i - 1) == b.charAt(j - 1) ? 0 : 1);
                cost[i][j] = Math.min(replaced, 1 + Math.min(cost[i - 1][j], cost[i][j - 1]));
                if (i > 1 && j > 1 && a.charAt(i - 1) == b.charAt(j - 2) && a.charAt(i - 2) == b.charAt(j - 1)) {
                    cost[i][j] = Math.min(cost[i][j], cost[i - 2][j - 2] + 1);
                }
            }
        }
        return cost[a.length()][b.length()];
    }

    /** The same name first, then the longest name found in a text such as "Maârif, près du marché". */
    private Optional<Place> findDistrict(String city, String district) {
        String text = SearchText.normalize(district);
        List<Place> districts = ofKind(Place.Kind.DISTRICT).filter(place -> place.city().equals(city)).toList();
        return districts.stream()
                .filter(place -> place.names().contains(text))
                .findFirst()
                .or(() -> districts.stream()
                        .filter(place -> longestNameIn(text, place) > 0)
                        .max(Comparator.comparingInt(place -> longestNameIn(text, place))));
    }

    private static int longestNameIn(String text, Place place) {
        String words = " " + text.replaceAll("[^\\p{L}\\p{N}]+", " ") + " ";
        return place.names().stream()
                .filter(name -> words.contains(" " + name + " "))
                .mapToInt(String::length)
                .max()
                .orElse(0);
    }

    private Stream<Place> ofKind(Place.Kind kind) {
        return places.stream().filter(place -> place.kind() == kind);
    }

    private static Optional<Place> closest(Stream<Place> candidates, GeoPoint point, double withinMeters) {
        return candidates
                .filter(place -> place.center().distanceTo(point) <= withinMeters)
                .min(Comparator.comparingDouble(place -> place.center().distanceTo(point)));
    }

    private static List<Place> read(String content) {
        List<Place> places = new ArrayList<>();
        content.lines().filter(line -> !line.isBlank() && !line.startsWith("#")).forEach(line -> {
            String[] columns = line.split("\\|", -1);
            String city = columns[0];
            boolean landmark = columns[1].startsWith("*");
            String name = columns[1].isEmpty() ? city : columns[1].substring(landmark ? 1 : 0);
            Place.Kind kind = columns[1].isEmpty() ? Place.Kind.CITY
                    : landmark ? Place.Kind.LANDMARK : Place.Kind.DISTRICT;
            String key = SearchText.normalize(city)
                    + (kind == Place.Kind.CITY ? "" : "/" + SearchText.normalize(name));
            List<String> names = Stream.concat(Stream.of(name), Stream.of(columns[4].split(",")))
                    .map(SearchText::normalize)
                    .filter(other -> !other.isEmpty())
                    .distinct()
                    .toList();
            GeoPoint center = new GeoPoint(Double.parseDouble(columns[2]), Double.parseDouble(columns[3]));
            places.add(new Place(key, name, city, kind, center, names));
        });
        return List.copyOf(places);
    }
}
