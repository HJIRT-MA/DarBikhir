package com.darbikhir.chat.service;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.common.geo.Place;
import com.darbikhir.common.geo.PlaceDirectory;
import com.darbikhir.explore.dto.ExploreListingPinDto;
import com.darbikhir.listing.dto.ListingSort;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.repository.ListingAreaSpecifications;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.listing.repository.ListingSpecifications;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;
import com.darbikhir.user.service.UserService;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/** The search of the chat. The visibility rules are those of the ordinary search. */
@Component
public class ListingFinder {

    static final int MAX_SHOWN = 8;
    private static final double DISTRICT_RADIUS_KM = 2;
    private static final double PLACE_RADIUS_KM = 3;
    private static final double UNKNOWN_CITY_RADIUS_KM = 15;
    private static final double WIDER = 3;
    private static final double MAX_RADIUS_KM = 50;

    private final ListingRepository listingRepository;
    private final PlaceDirectory directory;
    private final UserService userService;

    public ListingFinder(ListingRepository listingRepository, PlaceDirectory directory, UserService userService) {
        this.listingRepository = listingRepository;
        this.directory = directory;
        this.userService = userService;
    }

    /** @param alternatives one change that gives listings, only when nothing matches */
    record Found(List<ExploreListingPinDto> listings, long total, List<Alternative> alternatives) {
    }

    /** @param suggestion what the member can answer, in French like the rest of the application */
    record Alternative(String change, String suggestion, long listings) {
    }

    @Transactional(readOnly = true)
    public Found find(ListingCriteria criteria, Jwt jwt) {
        Page<Listing> page = listingRepository.findAll(matching(criteria, true), firstPage(criteria));
        UUID viewerId = userService.viewerId(jwt);
        List<UUID> ids = page.map(Listing::getId).getContent();
        Set<UUID> favorites = ids.isEmpty() ? Set.of() : listingRepository.findFavoriteIds(viewerId, ids);
        Set<String> cityKeys = directory.all().stream()
                .filter(place -> place.kind() == Place.Kind.CITY).map(Place::key).collect(Collectors.toSet());
        List<ExploreListingPinDto> listings = page.stream()
                .map(listing -> ExploreListingPinDto.from(
                        listing,
                        criteria.place() == null ? listing.getPosition() : center(criteria.place()),
                        listing.isPlaceChosen() || !cityKeys.contains(listing.getZoneKey()),
                        true, viewerId, favorites.contains(listing.getId())))
                .toList();
        return new Found(listings, page.getTotalElements(), ids.isEmpty() ? alternatives(criteria) : List.of());
    }

    /** One criterion is relaxed at a time, and only the changes that give a listing are offered. */
    private List<Alternative> alternatives(ListingCriteria criteria) {
        List<Alternative> found = new ArrayList<>();
        if (criteria.maxPrice() != null) {
            ListingCriteria dearer = criteria.withPrices(criteria.maxPrice(), null).withSort(ListingSort.PRICE_ASC);
            Page<Listing> cheapest = listingRepository.findAll(matching(dearer, false), firstPage(dearer));
            cheapest.stream().findFirst().map(Listing::getPrice).ifPresent(price -> {
                String amount = roundedUp(price).toPlainString();
                found.add(new Alternative("raise the maximum price to " + amount + " DH",
                        "Budget jusqu’à " + amount + " DH", count(criteria.withPrices(null, roundedUp(price)))));
            });
        }
        if (criteria.minPrice() != null) {
            add(found, criteria.withPrices(null, criteria.maxPrice()),
                    "remove the minimum price", "Sans prix minimum");
        }
        if (criteria.place() != null && criteria.place().kind() != PlaceKind.CITY) {
            double radius = Math.min(MAX_RADIUS_KM, Math.ceil(radiusKm(criteria) * WIDER));
            String distance = "%.0f km".formatted(radius);
            add(found, criteria.withPlace(criteria.place(), radius),
                    "search up to " + distance + " around", "Dans un rayon de " + distance);
        }
        if (criteria.bedrooms() != null || criteria.minBedrooms() != null) {
            add(found, criteria.withBedrooms(null, null),
                    "accept any number of bedrooms", "N’importe quel nombre de chambres");
        }
        if (criteria.propertyType() != null) {
            add(found, criteria.withPropertyType(null), "accept any type of property", "Tous les types de biens");
        }
        if (criteria.furnished() != null) {
            add(found, criteria.withFurnished(null), "accept furnished or not", "Meublé ou non");
        }
        if (!criteria.features().isEmpty()) {
            add(found, criteria.withFeatures(Set.of()), "accept without the equipment", "Sans les équipements");
        }
        return found;
    }

    private void add(List<Alternative> found, ListingCriteria criteria, String change, String suggestion) {
        long listings = count(criteria);
        if (listings > 0) {
            found.add(new Alternative(change, suggestion, listings));
        }
    }

    private long count(ListingCriteria criteria) {
        return listingRepository.count(matching(criteria, false));
    }

    static double radiusKm(ListingCriteria criteria) {
        if (criteria.radiusKm() != null) {
            return criteria.radiusKm();
        }
        return switch (criteria.place().kind()) {
            case CITY -> UNKNOWN_CITY_RADIUS_KM;
            case DISTRICT -> DISTRICT_RADIUS_KM;
            default -> PLACE_RADIUS_KM;
        };
    }

    private static Specification<Listing> matching(ListingCriteria criteria, boolean isSorted) {
        // A listing of an unknown city has no point, so it can be neither a card with a map button nor a pin.
        Specification<Listing> matching = ListingSpecifications.visibleMatching(criteria.toSearch())
                .and((root, query, cb) -> cb.isNotNull(root.get("zoneKey")));
        if (criteria.bedrooms() != null) {
            matching = matching.and((root, query, cb) -> cb.equal(root.get("bedrooms"), criteria.bedrooms()));
        }
        if (criteria.place() == null) {
            return matching;
        }
        matching = matching.and(area(criteria));
        return isSorted && criteria.sort() == null
                ? matching.and(ListingAreaSpecifications.closestFirst(center(criteria.place())))
                : matching;
    }

    /** A known city or district also holds the listings filed under its name, wherever their point is. */
    private static Specification<Listing> area(ListingCriteria criteria) {
        PlaceResponse place = criteria.place();
        boolean isKnownCity = place.kind() == PlaceKind.CITY && place.zoneKey() != null;
        if (isKnownCity && criteria.radiusKm() == null) {
            return filedUnder(place.zoneKey());
        }
        Specification<Listing> around =
                ListingAreaSpecifications.within(center(place), 1_000 * radiusKm(criteria));
        return place.kind() == PlaceKind.DISTRICT && place.zoneKey() != null
                ? around.or(filedUnder(place.zoneKey())) : around;
    }

    private static Specification<Listing> filedUnder(String zoneKey) {
        return (root, query, cb) -> cb.or(
                cb.equal(root.get("zoneKey"), zoneKey),
                cb.like(root.get("zoneKey"), zoneKey + "/%"));
    }

    private static Pageable firstPage(ListingCriteria criteria) {
        if (criteria.place() != null && criteria.sort() == null) {
            // The order comes from the distance.
            return PageRequest.of(0, MAX_SHOWN, Sort.unsorted());
        }
        return PageRequest.of(0, MAX_SHOWN,
                (criteria.sort() == null ? ListingSort.NEWEST : criteria.sort()).toSort());
    }

    private static GeoPoint center(PlaceResponse place) {
        return new GeoPoint(place.lat(), place.lng());
    }

    private static BigDecimal roundedUp(BigDecimal price) {
        return price.setScale(0, RoundingMode.CEILING);
    }
}
