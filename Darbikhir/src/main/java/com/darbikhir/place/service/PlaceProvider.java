package com.darbikhir.place.service;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.place.dto.PlaceResponse;

import java.util.List;

/** A geocoding service, so that it can be replaced or tested offline. */
public interface PlaceProvider {

    /**
     * Places of Morocco, the best first.
     *
     * @param near the places around it are preferred
     * @throws PlaceProviderException when the service does not answer
     */
    List<PlaceResponse> search(String text, GeoPoint near);
}
