package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ChatEvent;
import com.darbikhir.chat.dto.ChatEvent.Confirmation;
import com.darbikhir.chat.model.ToolCall;
import com.darbikhir.chat.model.ToolSpec;
import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ForbiddenOperationException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.exception.TooManyRequestsException;
import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.community.service.CommunityService;
import com.darbikhir.explore.dto.ExploreListingPinDto;
import com.darbikhir.listing.dto.ListingResponse;
import com.darbikhir.listing.dto.ListingSort;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import com.darbikhir.listing.service.ListingService;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;
import com.darbikhir.place.dto.PlaceSearchResponse;
import org.springframework.core.io.ClassPathResource;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.node.ObjectNode;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Consumer;
import java.util.stream.IntStream;

/**
 * What the assistant can do. Every tool calls the ordinary services with the token of the member, so it can
 * never read or change more than the member. No tool changes anything: it asks the member to confirm.
 */
@Component
class ChatTools {

    private static final String FILE = "chat/tools.json";
    private static final int MAX_DESCRIPTION = 600;
    private static final int MAX_PLACES = 4;
    private static final int MAX_COMMUNITIES = 5;
    private static final double MAX_RADIUS_KM = 50;
    private static final int MAX_BEDROOMS = 20;

    /** Criteria that the member no longer wants. */
    private enum Criterion {
        PLACE,
        PRICE,
        TYPE,
        RENTAL,
        BEDROOMS,
        FURNISHED,
        FEATURES
    }

    private final ObjectMapper objectMapper;
    private final ListingFinder listingFinder;
    private final PlaceFinder placeFinder;
    private final ListingService listingService;
    private final CommunityService communityService;
    private final AppGuide guide;
    private final List<ToolSpec> specs;

    ChatTools(
            ObjectMapper objectMapper,
            ListingFinder listingFinder,
            PlaceFinder placeFinder,
            ListingService listingService,
            CommunityService communityService,
            AppGuide guide) {
        this.objectMapper = objectMapper;
        this.listingFinder = listingFinder;
        this.placeFinder = placeFinder;
        this.listingService = listingService;
        this.communityService = communityService;
        this.guide = guide;
        this.specs = readSpecs();
    }

    List<ToolSpec> specs() {
        return specs;
    }

    /**
     * Runs a tool and sends to the application what it must show.
     *
     * @return the result for the model, in JSON
     */
    String run(ToolCall call, ChatConversation conversation, Jwt jwt, Consumer<ChatEvent> events) {
        ToolArguments arguments = new ToolArguments(call.arguments());
        Object result;
        try {
            result = switch (call.name()) {
                case "search_listings" -> searchListings(arguments, conversation, jwt, events);
                case "get_listing_details" -> details(arguments, conversation, jwt);
                case "show_on_map" -> showOnMap(conversation, events);
                case "find_place" -> findPlace(arguments, conversation, jwt, events);
                case "save_favorite" -> confirm(
                        Confirmation.Action.SAVE_FAVORITE, null, arguments, conversation, events);
                case "contact_owner" -> contactOwner(arguments, conversation, events);
                case "search_communities" -> searchCommunities(arguments, jwt, events);
                case "explain_app" -> explainApp(arguments, events);
                default -> error("This tool does not exist");
            };
        } catch (TooManyRequestsException ex) {
            result = error("Too many searches in a short time. Tell the user to try again later");
        } catch (ResourceNotFoundException | ForbiddenOperationException | BusinessRuleException ex) {
            result = error(ex.getMessage());
        }
        return objectMapper.writeValueAsString(result);
    }

    // --- Listings ---

    private Object searchListings(
            ToolArguments arguments, ChatConversation conversation, Jwt jwt, Consumer<ChatEvent> events) {
        ListingCriteria criteria = arguments.isTrue("newSearch") ? ListingCriteria.NONE : conversation.criteria();
        Optional<String> placeName = arguments.text("place");
        List<String> unknownWords = List.of();
        if (placeName.isPresent()) {
            PlaceSearchResponse places = placeFinder.find(placeName.get(), criteria.place(), jwt);
            if (places.places().isEmpty()) {
                return places.isComplete()
                        ? error("No place is called \"" + placeName.get() + "\". Ask the user for another name")
                        : error("The place search does not answer. Ask the user for a city or a district");
            }
            criteria = criteria.withPlace(places.places().getFirst(), null);
            unknownWords = places.ignoredWords();
        }
        criteria = refined(criteria, arguments, conversation.shown());

        ListingFinder.Found found = listingFinder.find(criteria, jwt);
        conversation.show(criteria, found.listings());
        events.accept(new ChatEvent.Listings(found.listings(), found.total(), toEvent(criteria)));

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("found", found.total());
        if (criteria.place() != null) {
            result.put("place", nameOf(criteria.place()));
        }
        if (!unknownWords.isEmpty()) {
            result.put("wordsNotFoundInPlaceName", unknownWords);
        }
        if (found.listings().isEmpty()) {
            result.put("alternatives", found.alternatives());
            result.put("next", "Say that nothing matches, then offer these alternatives. Buttons are already shown");
            if (!found.alternatives().isEmpty()) {
                events.accept(new ChatEvent.Suggestions(found.alternatives().stream()
                        .map(ListingFinder.Alternative::suggestion).toList()));
            }
        } else {
            result.put("shownAsCards", summaries(found.listings(), criteria.place() != null));
            result.put("next", "The cards are on the screen. Answer in one or two short sentences");
        }
        return result;
    }

    private static ListingCriteria refined(
            ListingCriteria start, ToolArguments arguments, List<ExploreListingPinDto> shown) {
        ListingCriteria criteria = start;
        for (Criterion removed : arguments.choices("remove", Criterion.class)) {
            criteria = switch (removed) {
                // A place given in the same call replaces the old one.
                case PLACE -> arguments.text("place").isPresent() ? criteria : criteria.withPlace(null, null);
                case PRICE -> criteria.withPrices(null, null);
                case TYPE -> criteria.withPropertyType(null);
                case RENTAL -> criteria.withRentalType(null);
                case BEDROOMS -> criteria.withBedrooms(null, null);
                case FURNISHED -> criteria.withFurnished(null);
                case FEATURES -> criteria.withFeatures(new HashSet<>());
            };
        }
        BigDecimal min = arguments.price("minPrice").orElse(criteria.minPrice());
        BigDecimal max = arguments.price("maxPrice").orElse(criteria.maxPrice());
        if (min != null && max != null && min.compareTo(max) > 0) {
            // The new limit wins over the old one; when both are new, they were only swapped.
            boolean areBothNew = arguments.price("minPrice").isPresent() && arguments.price("maxPrice").isPresent();
            BigDecimal low = areBothNew ? max : arguments.price("minPrice").isPresent() ? min : null;
            max = areBothNew ? min : arguments.price("minPrice").isPresent() ? null : max;
            min = low;
        }
        criteria = criteria.withPrices(min, max);

        if (arguments.isTrue("cheaper") && arguments.price("maxPrice").isEmpty()) {
            Optional<BigDecimal> cheapest =
                    shown.stream().map(ExploreListingPinDto::price).min(Comparator.naturalOrder());
            criteria = criteria.withPrices(null, cheapest.map(price -> price.subtract(BigDecimal.ONE))
                    .filter(price -> price.signum() > 0).orElse(criteria.maxPrice())).withSort(ListingSort.PRICE_ASC);
        }
        Optional<BigDecimal> radius = arguments.number("radiusKm")
                .filter(value -> value.doubleValue() >= 0.2 && value.doubleValue() <= MAX_RADIUS_KM);
        if (radius.isPresent() && criteria.place() != null) {
            criteria = criteria.withPlace(criteria.place(), radius.get().doubleValue());
        }
        Optional<Integer> exactly = arguments.count("bedrooms", 1, MAX_BEDROOMS);
        Optional<Integer> atLeast = arguments.count("minBedrooms", 1, MAX_BEDROOMS);
        if (exactly.isPresent() || atLeast.isPresent()) {
            criteria = criteria.withBedrooms(
                    exactly.orElse(null), exactly.isPresent() ? null : atLeast.orElse(null));
        }
        List<ListingFeature> features = arguments.choices("features", ListingFeature.class);
        if (!features.isEmpty()) {
            HashSet<ListingFeature> all = new HashSet<>(criteria.features());
            all.addAll(features);
            criteria = criteria.withFeatures(all);
        }
        criteria = criteria.withPropertyType(
                arguments.choice("propertyType", PropertyType.class).orElse(criteria.propertyType()));
        criteria = criteria.withRentalType(
                arguments.choice("rentalType", RentalType.class).orElse(criteria.rentalType()));
        criteria = criteria.withFurnished(arguments.flag("furnished").orElse(criteria.furnished()));
        return criteria.withSort(arguments.choice("sort", ListingSort.class).orElse(criteria.sort()));
    }

    /** Only facts of the listings, never the free description. */
    static List<Map<String, Object>> summaries(List<ExploreListingPinDto> listings, boolean hasPlace) {
        return IntStream.range(0, listings.size()).mapToObj(index -> {
            ExploreListingPinDto listing = listings.get(index);
            Map<String, Object> summary = new LinkedHashMap<>();
            summary.put("number", index + 1);
            summary.put("title", listing.title());
            summary.put("priceDh", listing.price().stripTrailingZeros().toPlainString());
            summary.put("per", listing.rentalPeriod());
            summary.put("type", listing.propertyType());
            summary.put("bedrooms", listing.bedrooms());
            summary.put("furnished", listing.furnished());
            summary.put("where", listing.district() + ", " + listing.city());
            if (hasPlace) {
                summary.put("distanceKm", Math.round(listing.distanceMeters() / 100.0) / 10.0);
            }
            return summary;
        }).toList();
    }

    private Object details(ToolArguments arguments, ChatConversation conversation, Jwt jwt) {
        Optional<ExploreListingPinDto> shown = chosen(arguments, conversation);
        if (shown.isEmpty()) {
            return noSuchListing(conversation);
        }
        ListingResponse listing = listingService.get(shown.get().id(), jwt);
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("title", listing.title());
        result.put("priceDh", listing.price().stripTrailingZeros().toPlainString());
        result.put("bedrooms", listing.bedrooms());
        result.put("bathrooms", listing.bathrooms());
        result.put("areaM2", listing.area());
        result.put("furnished", listing.furnished());
        result.put("equipment", listing.features());
        result.put("availableFrom", listing.availableFrom() == null ? "not specified" : listing.availableFrom());
        result.put("ownerIsVerifiedAgent", listing.ownerVerified());
        result.put("descriptionWrittenByTheOwner", listing.description()
                .substring(0, Math.min(MAX_DESCRIPTION, listing.description().length())));
        return result;
    }

    private Object showOnMap(ChatConversation conversation, Consumer<ChatEvent> events) {
        if (conversation.shown().isEmpty()) {
            return error("There is no listing to show. Search first");
        }
        events.accept(new ChatEvent.MapSelection(conversation.shown()));
        return Map.of("shownOnMap", conversation.shown().size());
    }

    // --- Places ---

    private Object findPlace(
            ToolArguments arguments, ChatConversation conversation, Jwt jwt, Consumer<ChatEvent> events) {
        String name = arguments.text("name").orElse("");
        PlaceSearchResponse found = placeFinder.find(name, conversation.criteria().place(), jwt);
        List<PlaceResponse> places = found.places().stream().limit(MAX_PLACES).toList();
        if (places.isEmpty()) {
            return error(found.isComplete() ? "No place has this name" : "The place search does not answer");
        }
        events.accept(new ChatEvent.Places(places));
        return Map.of("places", places.stream().map(ChatTools::nameOf).toList(),
                "next", "The places are on the screen with a map button");
    }

    // --- Actions that need the member ---

    private Object contactOwner(
            ToolArguments arguments, ChatConversation conversation, Consumer<ChatEvent> events) {
        if (chosen(arguments, conversation).filter(ExploreListingPinDto::isMine).isPresent()) {
            return error("This listing belongs to the user, who cannot contact themselves");
        }
        return arguments.text("message")
                .map(message -> confirm(
                        Confirmation.Action.CONTACT_OWNER, message, arguments, conversation, events))
                .orElseGet(() -> error("Write the message to the owner"));
    }

    private Object confirm(
            Confirmation.Action action, String message, ToolArguments arguments, ChatConversation conversation,
            Consumer<ChatEvent> events) {
        Optional<ExploreListingPinDto> listing = chosen(arguments, conversation);
        if (listing.isEmpty()) {
            return noSuchListing(conversation);
        }
        Confirmation confirmation = new Confirmation(UUID.randomUUID(), action, listing.get(), message);
        conversation.ask(confirmation);
        events.accept(confirmation);
        return Map.of("done", false, "next", "Nothing is done yet. Ask the user to check and press the button");
    }

    // --- The rest of the application ---

    private Object searchCommunities(ToolArguments arguments, Jwt jwt, Consumer<ChatEvent> events) {
        List<CommunityResponse> communities = communityService.search(arguments.text("text").orElse(""), jwt)
                .stream().limit(MAX_COMMUNITIES).toList();
        if (communities.isEmpty()) {
            return error("No community matches. The user can create one in the app");
        }
        events.accept(new ChatEvent.Communities(communities));
        return Map.of("communities", communities.stream()
                        .map(community -> Map.of("name", community.name(), "members", community.memberCount()))
                        .toList(),
                "next", "The communities are on the screen with a button");
    }

    private Object explainApp(ToolArguments arguments, Consumer<ChatEvent> events) {
        return guide.find(arguments.text("topic").orElse(""), SecurityContextHolder.getContext().getAuthentication())
                .<Object>map(topic -> {
                    events.accept(new ChatEvent.Screen(topic.button(), topic.route()));
                    return Map.of("steps", topic.steps(), "button", topic.button(), "next",
                            "Give all these steps in order, as a short numbered list in the language of the user. "
                                    + "Keep the names between « » in French, as they are on the screen");
                })
                .orElseGet(() -> error("Unknown topic. The topics are " + String.join(", ", guide.names())));
    }

    // --- Shared ---

    private static Optional<ExploreListingPinDto> chosen(ToolArguments arguments, ChatConversation conversation) {
        List<ExploreListingPinDto> shown = conversation.shown();
        return arguments.count("number", 1, Math.max(1, shown.size()))
                .filter(number -> number <= shown.size())
                .map(number -> shown.get(number - 1));
    }

    private static Object noSuchListing(ChatConversation conversation) {
        int shown = conversation.shown().size();
        return error(shown == 0
                ? "No listing is on the screen. Search first"
                : "Ask which listing the user means: they are numbered from 1 to " + shown);
    }

    private static Map<String, Object> error(String message) {
        return Map.of("error", message);
    }

    static String nameOf(PlaceResponse place) {
        return place.address().isBlank() ? place.name() : place.name() + ", " + place.address();
    }

    private static ChatEvent.Criteria toEvent(ListingCriteria criteria) {
        boolean isWholeCity = criteria.place() != null && criteria.place().kind() == PlaceKind.CITY
                && criteria.radiusKm() == null;
        return new ChatEvent.Criteria(
                criteria.place(),
                criteria.place() == null || isWholeCity ? null : ListingFinder.radiusKm(criteria),
                criteria.minPrice(), criteria.maxPrice(), criteria.propertyType(), criteria.rentalType(),
                criteria.bedrooms(), criteria.minBedrooms(), criteria.furnished(), criteria.features());
    }

    private List<ToolSpec> readSpecs() {
        try (InputStream file = new ClassPathResource(FILE).getInputStream()) {
            List<ToolSpec> read = new ArrayList<>();
            for (JsonNode tool : objectMapper.readTree(file)) {
                String description = tool.path("description").asString();
                if (tool.path("name").asString().equals("explain_app")) {
                    description += " Topics: " + guide.summary();
                    ((ObjectNode) tool.path("parameters").path("properties").path("topic"))
                            .set("enum", objectMapper.valueToTree(guide.names()));
                }
                read.add(new ToolSpec(tool.path("name").asString(), description, tool.path("parameters")));
            }
            return List.copyOf(read);
        } catch (IOException ex) {
            throw new UncheckedIOException("Cannot read " + FILE, ex);
        }
    }
}
