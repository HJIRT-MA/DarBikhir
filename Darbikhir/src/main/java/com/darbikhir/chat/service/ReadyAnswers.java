package com.darbikhir.chat.service;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.math.BigDecimal;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;
import java.util.stream.IntStream;

import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

import com.darbikhir.explore.dto.ExploreListingPinDto;
import com.darbikhir.listing.dto.ListingResponse;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;

import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * The sentences for the results that need no thought. The server writes them itself: they are correct in every
 * language, invent nothing, and the member does not wait for the model a second time.
 */
@Component
class ReadyAnswers {

    private static final List<String> FILES = List.of("chat/answers.json", "chat/actions.json");

    private final Map<String, Map<ReplyLanguage, String>> texts;

    ReadyAnswers(ObjectMapper objectMapper) {
        Map<String, Map<ReplyLanguage, String>> read = new HashMap<>();
        for (String name : FILES) {
            try (InputStream file = new ClassPathResource(name).getInputStream()) {
                read.putAll(objectMapper.readValue(
                        file, new TypeReference<Map<String, Map<ReplyLanguage, String>>>() {
                        }));
            } catch (IOException ex) {
                throw new UncheckedIOException("Cannot read " + name, ex);
            }
        }
        this.texts = Map.copyOf(read);
    }

    Map<String, Map<ReplyLanguage, String>> texts() {
        return texts;
    }

    /** @param values the name and the value of each placeholder */
    String say(ReplyLanguage language, String key, String... values) {
        String text = texts.get(key).get(language);
        for (int i = 0; i < values.length; i += 2) {
            text = text.replace("{" + values[i] + "}", values[i + 1]);
        }
        return text;
    }

    String found(ReplyLanguage language, ListingFinder.Found found, PlaceResponse place, List<String> missingWords) {
        String where = where(language, place);
        int shown = found.listings().size();
        String text;
        if (shown == 0) {
            text = say(language, found.alternatives().isEmpty() ? "nothing" : "nothingBut", "where", where);
        } else {
            String key = found.total() > shown ? "foundMany" : shown == 1 ? "foundOne" : "found";
            text = say(language, key, "total", Long.toString(found.total()), "shown", Integer.toString(shown),
                    "prices", prices(language, found.listings()), "where", where);
        }
        return missingWords.isEmpty() ? text
                : say(language, "missingWords", "words", String.join(" ", missingWords)) + text;
    }

    /** "Jusqu’à 10 km (3)": what changes, and how many listings it gives. */
    String suggestion(ReplyLanguage language, ListingFinder.Alternative alternative) {
        return say(language, "try." + alternative.change(), "value", alternative.value())
                + " (" + alternative.listings() + ")";
    }

    String details(ReplyLanguage language, ListingResponse listing) {
        String notGiven = say(language, "notGiven");
        String features = listing.features().stream().sorted()
                .map(feature -> say(language, feature.name())).collect(Collectors.joining(", "));
        // The title comes last: it is written by a member and may contain anything.
        return say(language, "details",
                "price", plain(listing.price()),
                "bedrooms", Objects.toString(listing.bedrooms(), notGiven),
                "bathrooms", Objects.toString(listing.bathrooms(), notGiven),
                "area", Objects.toString(listing.area(), notGiven),
                "furnished", say(language, listing.furnished() ? "furnished" : "notFurnished"),
                "features", features.isEmpty() ? notGiven : features,
                "date", Objects.toString(listing.availableFrom(), notGiven),
                "title", listing.title());
    }

    String steps(ReplyLanguage language, List<String> steps) {
        return IntStream.range(0, steps.size()).mapToObj(index -> "\n" + (index + 1) + ". " + steps.get(index))
                .collect(Collectors.joining("", say(language, "steps"), ""))
                // The name of a button is never cut from its quotes at the end of a line.
                .replace("« ", "«\u00A0").replace(" »", "\u00A0»");
    }

    private String where(ReplyLanguage language, PlaceResponse place) {
        if (place == null) {
            return "";
        }
        boolean isArea = place.kind() == PlaceKind.CITY || place.kind() == PlaceKind.DISTRICT;
        return say(language, isArea ? "inPlace" : "nearPlace", "place", place.name());
    }

    /** A night and a month cannot be compared, so their prices are left to the cards. */
    private String prices(ReplyLanguage language, List<ExploreListingPinDto> listings) {
        if (listings.stream().map(ExploreListingPinDto::rentalPeriod).distinct().count() > 1) {
            return "";
        }
        List<BigDecimal> prices = listings.stream().map(ExploreListingPinDto::price)
                .sorted(Comparator.naturalOrder()).toList();
        String low = plain(prices.getFirst());
        String high = plain(prices.getLast());
        return say(language, low.equals(high) ? "onePrice" : "prices", "low", low, "high", high);
    }

    private static String plain(BigDecimal price) {
        return price.stripTrailingZeros().toPlainString();
    }
}
