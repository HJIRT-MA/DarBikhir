package com.darbikhir.listing.service;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.common.geo.Place;
import com.darbikhir.common.geo.PlaceDirectory;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.repository.ListingRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;
import java.util.concurrent.ThreadLocalRandom;

/**
 * Puts the listings on the map from their city and district. The private address is never used, and the
 * listings of a district are scattered around its center: the position says nothing about the real street.
 */
@Component
public class ListingPositions {

    private static final Logger log = LoggerFactory.getLogger(ListingPositions.class);
    private static final double DISTRICT_SPREAD_METERS = 250;
    private static final double CITY_SPREAD_METERS = 1_500;

    private final PlaceDirectory places;
    private final ListingRepository listingRepository;

    public ListingPositions(PlaceDirectory places, ListingRepository listingRepository) {
        this.places = places;
        this.listingRepository = listingRepository;
    }

    /** The marker only moves when the place changes, not each time the owner edits the text. */
    void refresh(Listing listing) {
        Optional<Place> place = places.locate(listing.getCity(), listing.getDistrict());
        if (place.isEmpty()) {
            listing.removeFromMap();
        } else if (!place.get().key().equals(listing.getZoneKey())) {
            listing.placeAt(place.get().key(), scatter(place.get()));
        }
    }

    /** Listings written before the map existed, or whose place was added to the directory since. */
    @EventListener(ApplicationReadyEvent.class)
    @Transactional
    public void placeMissing() {
        int placed = 0;
        for (ListingRepository.Unplaced listing : listingRepository.findUnplaced()) {
            Optional<Place> place = places.locate(listing.city(), listing.district());
            if (place.isPresent()) {
                GeoPoint position = scatter(place.get());
                placed += listingRepository.place(
                        listing.id(), place.get().key(), position.latitude(), position.longitude());
            }
        }
        if (placed > 0) {
            log.info("{} listings were put on the map", placed);
        }
    }

    private static GeoPoint scatter(Place place) {
        double spread = place.kind() == Place.Kind.CITY ? CITY_SPREAD_METERS : DISTRICT_SPREAD_METERS;
        return place.center().scattered(spread, ThreadLocalRandom.current());
    }
}
