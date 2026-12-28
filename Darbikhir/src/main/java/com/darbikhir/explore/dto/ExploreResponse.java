package com.darbikhir.explore.dto;

import java.util.List;

/**
 * @param primaryOffers     one page of the matching listings of the area, closest first
 * @param nearbyOffers      closest matching listings around the area, only with the first page
 * @param totalInZone       matching listings of the area, all pages together
 * @param suggestedZoneName closest known place to the anchor, or null
 */
public record ExploreResponse(
        List<ExploreListingPinDto> primaryOffers,
        List<ExploreListingPinDto> nearbyOffers,
        long totalInZone,
        String suggestedZoneName
) {
}
