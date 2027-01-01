package com.darbikhir.chat.service;

import com.darbikhir.chat.model.ToolCall;
import com.darbikhir.listing.dto.ListingSearchRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import org.springframework.util.CollectionUtils;
import org.springframework.util.StringUtils;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.ObjectNode;

import java.util.Optional;
import java.util.regex.Pattern;
import java.util.stream.Stream;

/** Understands a search without the model, so that DarAI still finds homes when the model is off. */
@Component
class SentenceReader {

    /** In Arabic, "in", "to" and "for" are written with the article of the next word. */
    private static final Pattern JOINED = Pattern.compile("(?<![\\p{L}\\p{N}])[فبو](ال\\p{IsArabic}{2,})");
    /** "مدرسة emsi": the map may know the name without the kind of place. */
    private static final Pattern KIND_OF_PLACE = Pattern.compile(
            "(?<![\\p{L}\\p{N}])(?:ال)?(?:مدرسة|جامعة|كلية|lmadrasa|madrasa|medrasa|ecole|universite|faculte|school|university)"
                    + "(?![\\p{L}\\p{N}])");

    private final RuleBasedQueryParser parser;
    private final PlaceFinder placeFinder;
    private final ObjectMapper objectMapper;

    SentenceReader(RuleBasedQueryParser parser, PlaceFinder placeFinder, ObjectMapper objectMapper) {
        this.parser = parser;
        this.placeFinder = placeFinder;
        this.objectMapper = objectMapper;
    }

    /** The search that the model would have asked for, or empty when the sentence is not a search. */
    Optional<ToolCall> search(String text, Jwt jwt) {
        ListingSearchRequest understood = parser.parse(JOINED.matcher(text).replaceAll("$1"), 0, 1);
        ObjectNode arguments = objectMapper.createObjectNode();
        placeIn(understood, jwt).ifPresent(place -> arguments.put("place", place).put("newSearch", true));
        if (understood.minPrice() != null) {
            arguments.put("minPrice", understood.minPrice());
        }
        if (understood.maxPrice() != null) {
            arguments.put("maxPrice", understood.maxPrice());
        }
        // "Dar" is any home, not only a house.
        if (understood.propertyType() != null && MemberWords.mayNameAType(text)) {
            arguments.put("propertyType", understood.propertyType().name());
        }
        if (understood.rentalType() != null) {
            arguments.put("rentalType", understood.rentalType().name());
        }
        if (understood.minBedrooms() != null) {
            arguments.put("bedrooms", understood.minBedrooms()).put("orMoreBedrooms", true);
        }
        if (understood.furnished() != null) {
            arguments.put("furnished", understood.furnished());
        }
        if (!CollectionUtils.isEmpty(understood.features())) {
            ArrayNode features = arguments.putArray("features");
            understood.features().forEach(feature -> features.add(feature.name()));
        }
        return arguments.isEmpty() ? Optional.empty() : Optional.of(new ToolCall("search_listings", arguments));
    }

    ToolCall searchAt(String place) {
        return new ToolCall("search_listings",
                objectMapper.createObjectNode().put("place", place).put("newSearch", true));
    }

    /** The words left may name a district, or mean nothing: they only count when the map knows them. */
    Optional<String> placeIn(ListingSearchRequest understood, Jwt jwt) {
        String words = StringUtils.hasText(understood.q()) ? understood.q().trim() : null;
        String city = StringUtils.hasText(understood.city()) ? understood.city().trim() : null;
        String shorter = words == null ? null : KIND_OF_PLACE.matcher(words).replaceAll(" ").trim();
        return Stream.of(words == null ? null : city == null ? words : words + " " + city,
                        words == null || shorter.equals(words) || shorter.length() < 3 ? null
                                : city == null ? shorter : shorter + " " + city,
                        city)
                .filter(StringUtils::hasText)
                .filter(name -> {
                    var found = placeFinder.find(name, null, jwt);
                    return !found.places().isEmpty() && found.ignoredWords().isEmpty();
                })
                .findFirst();
    }
}
