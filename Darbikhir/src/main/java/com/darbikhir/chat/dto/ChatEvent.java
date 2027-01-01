package com.darbikhir.chat.dto;

import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.explore.dto.ExploreListingPinDto;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import com.darbikhir.place.dto.PlaceResponse;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/** What the application receives while the assistant answers, one server-sent event each. */
public sealed interface ChatEvent {

    /** Name of the server-sent event. */
    String name();

    /** @param language of the answer, for the words that the application adds around it */
    record Started(UUID conversationId, String language) implements ChatEvent {
        @Override
        public String name() {
            return "started";
        }
    }

    /** A tool is running, so the wait has a reason. */
    record Working(String tool) implements ChatEvent {
        @Override
        public String name() {
            return "working";
        }
    }

    /** The next piece of the answer. */
    record Text(String text) implements ChatEvent {
        @Override
        public String name() {
            return "text";
        }
    }

    /** @param total matching listings, of which only the first ones are given */
    record Listings(List<ExploreListingPinDto> listings, long total, Criteria criteria) implements ChatEvent {
        @Override
        public String name() {
            return "listings";
        }
    }

    /** What the search understood, for the member to check. */
    record Criteria(
            PlaceResponse place,
            Double radiusKm,
            BigDecimal minPrice,
            BigDecimal maxPrice,
            PropertyType propertyType,
            RentalType rentalType,
            Integer bedrooms,
            Integer minBedrooms,
            Boolean furnished,
            Set<ListingFeature> features
    ) {
    }

    /** Opens the map with exactly these listings. */
    record MapSelection(List<ExploreListingPinDto> listings) implements ChatEvent {
        @Override
        public String name() {
            return "map";
        }
    }

    record Places(List<PlaceResponse> places) implements ChatEvent {
        @Override
        public String name() {
            return "places";
        }
    }

    record Communities(List<CommunityResponse> communities) implements ChatEvent {
        @Override
        public String name() {
            return "communities";
        }
    }

    /**
     * Things of the member or of the application that are not listings of the search.
     *
     * @param isChoice true when the member has to choose one: a tap answers with its number instead of opening it
     */
    record Items(List<Item> items, boolean isChoice) implements ChatEvent {
        @Override
        public String name() {
            return "items";
        }
    }

    /** @param route null when there is nothing to open */
    record Item(String title, String subtitle, String route) {
    }

    /** A button to a screen of the application. @param opens true to open it at once, because the member asked */
    record Screen(String label, String route, boolean opens) implements ChatEvent {
        @Override
        public String name() {
            return "screen";
        }
    }

    /**
     * What the member can answer with one tap.
     *
     * @param isChoice true for the answers to a question; false for searches that give a result, now and later
     */
    record Suggestions(List<String> suggestions, boolean isChoice) implements ChatEvent {
        @Override
        public String name() {
            return "suggestions";
        }
    }

    /**
     * An action ready to run, with every detail. Nothing happens before the member accepts.
     *
     * @param title      the question, for example "Create this community?"
     * @param target     what the action is about, or null
     * @param listing    the listing it is about, or null
     * @param needsPhoto true when the application must add photos before it is published
     * @param labels     texts of the card in the language of the conversation, see {@code card.*} in actions.json
     */
    record Confirmation(
            UUID confirmationId,
            ActionType action,
            String title,
            String target,
            ExploreListingPinDto listing,
            List<Field> fields,
            boolean needsPhoto,
            Map<String, String> labels
    ) implements ChatEvent {

        @Override
        public String name() {
            return "confirmation";
        }
    }

    /**
     * @param value     as the server reads it, sent back when the member changes it
     * @param text      as the member reads it; empty when nothing is given
     * @param isEditable false for a detail that identifies the action, such as the offer to accept
     * @param options   the only values accepted, or empty
     */
    record Field(
            String field, String label, Kind kind, String value, String text, boolean isEditable, boolean isRequired,
            int min, int max, List<Option> options) {

        public enum Kind {
            TEXT,
            LONG_TEXT,
            NUMBER,
            CHOICE,
            DATE,
            DATE_TIME,
            PLACE,
            PHONE
        }
    }

    record Option(String value, String label) {
    }

    record Failed(Reason reason) implements ChatEvent {

        public enum Reason {
            /** The model is off, too slow or broken. */
            ASSISTANT_UNAVAILABLE,
            /** Too many members are waiting. */
            ASSISTANT_BUSY
        }

        @Override
        public String name() {
            return "failed";
        }
    }

    record Finished() implements ChatEvent {
        @Override
        public String name() {
            return "finished";
        }
    }
}
