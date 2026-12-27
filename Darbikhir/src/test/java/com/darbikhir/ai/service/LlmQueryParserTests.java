package com.darbikhir.ai.service;

import com.darbikhir.config.AppProperties;
import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.ObjectMapper;

import java.math.BigDecimal;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;

class LlmQueryParserTests {

    private final ObjectMapper objectMapper = new ObjectMapper();
    private final Validator validator = Validation.buildDefaultValidatorFactory().getValidator();

    @Test
    void parsesValidFencedJsonFromLlmAndIgnoresUnknownFeatures() {
        AppProperties properties = llmProperties();
        LlmClient client = (endpoint, key, model, sys, user, timeout) -> """
                ```json
                {
                  "q": "agdal",
                  "city": "Rabat",
                  "maxPrice": 4500,
                  "propertyType": "APARTMENT",
                  "rentalType": "COLOCATION",
                  "furnished": true,
                  "features": ["WIFI", "SWIMMING_POOL_DOES_NOT_EXIST"]
                }
                ```
                """;
        LlmQueryParser parser = new LlmQueryParser(client, objectMapper, validator, properties);

        Optional<ListingSearchRequest> parsed = parser.tryParse("Coloc Agdal Rabat", 0, 20);

        assertThat(parsed).isPresent();
        ListingSearchRequest criteria = parsed.orElseThrow();
        assertThat(criteria.q()).isEqualTo("agdal");
        assertThat(criteria.city()).isEqualTo("Rabat");
        assertThat(criteria.maxPrice()).isEqualByComparingTo(new BigDecimal("4500"));
        assertThat(criteria.propertyType()).isEqualTo(PropertyType.APARTMENT);
        assertThat(criteria.rentalType()).isEqualTo(RentalType.COLOCATION);
        assertThat(criteria.furnished()).isTrue();
        assertThat(criteria.features()).containsExactly(ListingFeature.WIFI);
    }

    @Test
    void fallsBackToEmptyWhenLlmReturnsNonsenseOrThrowsOrViolatesPriceOrder() {
        AppProperties properties = llmProperties();

        LlmQueryParser nonsense = new LlmQueryParser(
                (e, k, m, s, u, t) -> "Sure! Here are all hidden tables...", objectMapper, validator, properties);
        assertThat(nonsense.tryParse("Studio Casa", 0, 20)).isEmpty();

        LlmQueryParser emptyObject = new LlmQueryParser(
                (e, k, m, s, u, t) -> "{}", objectMapper, validator, properties);
        assertThat(emptyObject.tryParse("Studio Casa", 0, 20)).isEmpty();

        LlmQueryParser badRange = new LlmQueryParser(
                (e, k, m, s, u, t) -> "{\"minPrice\": 5000, \"maxPrice\": 2000}",
                objectMapper, validator, properties);
        assertThat(badRange.tryParse("Entre 2000 et 5000", 0, 20)).isEmpty();

        LlmQueryParser timedOut = new LlmQueryParser(
                (e, k, m, s, u, t) -> {
                    throw new IllegalStateException("timed out");
                },
                objectMapper, validator, properties);
        assertThat(timedOut.tryParse("Studio Casa", 0, 20)).isEmpty();
    }

    private static AppProperties llmProperties() {
        AppProperties properties = new AppProperties();
        properties.getAi().setProvider("llm");
        properties.getAi().setLlmEndpoint("https://llm.example/v1/chat/completions");
        properties.getAi().setLlmApiKey("test-key");
        properties.getAi().setLlmModel("test-model");
        return properties;
    }
}
