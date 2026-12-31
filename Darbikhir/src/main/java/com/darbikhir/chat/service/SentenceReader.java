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
import java.util.stream.Stream;

/** Understands a search without the model, so that DarAI still finds homes when the model is off. */
@Component
class SentenceReader {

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
        ListingSearchRequest understood = parser.parse(text, 0, 1);
        ObjectNode arguments = objectMapper.createObjectNode();
        placeIn(understood, jwt).ifPresent(place -> arguments.put("place", place).put("newSearch", true));
        if (understood.minPrice() != null) {
            arguments.put("minPrice", understood.minPrice());
        }
        if (understood.maxPrice() != null) {
            arguments.put("maxPrice", understood.maxPrice());
        }
        if (understood.propertyType() != null) {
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

    /** The words left may name a district, or mean nothing: they only count when the map knows them. */
    private Optional<String> placeIn(ListingSearchRequest understood, Jwt jwt) {
        String words = StringUtils.hasText(understood.q()) ? understood.q().trim() : null;
        String city = StringUtils.hasText(understood.city()) ? understood.city().trim() : null;
        return Stream.of(words == null ? null : city == null ? words : words + " " + city, city)
                .filter(StringUtils::hasText)
                .filter(name -> {
                    var found = placeFinder.find(name, null, jwt);
                    return !found.places().isEmpty() && found.ignoredWords().isEmpty();
                })
                .findFirst();
    }
}
