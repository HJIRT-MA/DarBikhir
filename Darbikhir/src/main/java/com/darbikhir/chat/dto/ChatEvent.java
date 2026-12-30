package com.darbikhir.chat.dto;

import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.explore.dto.ExploreListingPinDto;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import com.darbikhir.place.dto.PlaceResponse;

import java.math.BigDecimal;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/** What the application receives while the assistant answers, one server-sent event each. */
public sealed interface ChatEvent {

    /** Name of the server-sent event. */
    String name();

    record Started(UUID conversationId) implements ChatEvent {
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

    /** A button to a screen of the application. */
    record Screen(String label, String route) implements ChatEvent {
        @Override
        public String name() {
            return "screen";
        }
    }

    /** Answers the member can give with one tap. */
    record Suggestions(List<String> suggestions) implements ChatEvent {
        @Override
        public String name() {
            return "suggestions";
        }
    }

    /** Nothing happens before the member accepts. @param message null when there is nothing to write */
    record Confirmation(UUID confirmationId, Action action, ExploreListingPinDto listing, String message)
            implements ChatEvent {

        public enum Action {
            SAVE_FAVORITE,
            CONTACT_OWNER
        }

        @Override
        public String name() {
            return "confirmation";
        }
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
