package com.darbikhir.explore.service;

import com.darbikhir.common.geo.GeoBox;
import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.common.geo.Place;
import com.darbikhir.common.geo.PlaceDirectory;
import com.darbikhir.explore.dto.ExploreAreaRequest;
import com.darbikhir.explore.dto.ExploreListingPinDto;
import com.darbikhir.explore.dto.ExploreResponse;
import com.darbikhir.explore.dto.ExploreZoneResponse;
import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.listing.repository.ListingRepository.ZoneCount;
import com.darbikhir.user.service.UserService;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import java.util.stream.Stream;

import static com.darbikhir.listing.repository.ListingAreaSpecifications.beyond;
import static com.darbikhir.listing.repository.ListingAreaSpecifications.closestFirst;
import static com.darbikhir.listing.repository.ListingAreaSpecifications.inside;
import static com.darbikhir.listing.repository.ListingAreaSpecifications.outside;
import static com.darbikhir.listing.repository.ListingAreaSpecifications.within;
import static com.darbikhir.listing.repository.ListingSpecifications.visibleMatching;

/** The published listings on a map. The visibility rules and the filters are those of the J2 search. */
@Service
public class ExploreService {

    private static final int DEFAULT_SIZE = 50;
    private static final int MAX_NEARBY = 20;
    private static final double MIN_EXTRA_RADIUS_METERS = 5_000;
    private static final double EXTRA_BOX_SHARE = 0.5;

    private final ListingRepository listingRepository;
    private final PlaceDirectory places;
    private final UserService userService;

    public ExploreService(ListingRepository listingRepository, PlaceDirectory places, UserService userService) {
        this.listingRepository = listingRepository;
        this.places = places;
        this.userService = userService;
    }

    @Transactional(readOnly = true)
    public ExploreResponse explore(ExploreAreaRequest area, ListingSearchRequest search, Jwt jwt) {
        GeoPoint anchor = area.anchor();
        Specification<Listing> matching = visibleMatching(search).and(closestFirst(anchor));
        Pageable pageable = PageRequest.of(
                search.page() == null ? 0 : search.page(), search.size() == null ? DEFAULT_SIZE : search.size());

        Page<Listing> primary = listingRepository.findAll(matching.and(zone(area)), pageable);
        List<Listing> nearby = area.wantsAlternatives() && pageable.getPageNumber() == 0
                ? listingRepository.findAll(matching.and(around(area)), PageRequest.of(0, MAX_NEARBY)).getContent()
                : List.of();

        UUID viewerId = userService.viewerId(jwt);
        List<UUID> shown = Stream.concat(primary.stream(), nearby.stream()).map(Listing::getId).toList();
        Set<UUID> favorites = jwt == null || shown.isEmpty()
                ? Set.of()
                : listingRepository.findFavoriteIds(viewerId, shown);
        Set<String> cityKeys = places.all().stream()
                .filter(place -> place.kind() == Place.Kind.CITY).map(Place::key).collect(Collectors.toSet());

        return new ExploreResponse(
                primary.map(listing -> pin(listing, true, anchor, cityKeys, viewerId, jwt, favorites)).getContent(),
                nearby.stream().map(listing -> pin(listing, false, anchor, cityKeys, viewerId, jwt, favorites)).toList(),
                primary.getTotalElements(),
                places.nearest(anchor).map(Place::name).orElse(null));
    }

    @Transactional(readOnly = true)
    public List<ExploreZoneResponse> zones() {
        Map<String, ZoneCount> counts = listingRepository.countVisibleByZone().stream()
                .collect(Collectors.toMap(ZoneCount::zoneKey, Function.identity()));
        return places.all().stream().map(place -> toZone(place, counts)).toList();
    }

    private static Specification<Listing> zone(ExploreAreaRequest area) {
        GeoBox box = area.box();
        return box == null ? within(area.center(), area.radiusMeters()) : inside(box);
    }

    /** The same criteria a little further away; the budget is never relaxed. */
    private static Specification<Listing> around(ExploreAreaRequest area) {
        GeoBox box = area.box();
        if (box != null) {
            return inside(box.grown(EXTRA_BOX_SHARE)).and(outside(box));
        }
        double radius = area.radiusMeters();
        return within(area.center(), radius + Math.max(radius, MIN_EXTRA_RADIUS_METERS))
                .and(beyond(area.center(), radius));
    }

    private static ExploreListingPinDto pin(
            Listing listing, boolean primary, GeoPoint anchor, Set<String> cityKeys, UUID viewerId, Jwt jwt,
            Set<UUID> favorites) {
        return ExploreListingPinDto.from(
                listing, anchor, listing.isPlaceChosen() || !cityKeys.contains(listing.getZoneKey()), primary, viewerId,
                jwt == null ? null : favorites.contains(listing.getId()));
    }

    /** The count of a city includes its districts. */
    private static ExploreZoneResponse toZone(Place place, Map<String, ZoneCount> counts) {
        List<ZoneCount> included = counts.values().stream()
                .filter(count -> count.zoneKey().equals(place.key())
                        || (place.kind() == Place.Kind.CITY && count.zoneKey().startsWith(place.key() + "/")))
                .toList();
        BigDecimal minPrice = included.stream()
                .map(ZoneCount::minMonthlyPrice)
                .filter(price -> price != null)
                .min(BigDecimal::compareTo)
                .orElse(null);
        return new ExploreZoneResponse(
                place.key(), place.name(), place.city(), place.kind(),
                place.center().latitude(), place.center().longitude(), place.names(),
                place.kind() == Place.Kind.LANDMARK
                        ? null : (Long) included.stream().mapToLong(ZoneCount::listings).sum(),
                minPrice);
    }
}
