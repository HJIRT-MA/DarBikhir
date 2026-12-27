package com.darbikhir.ai.dto;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.listing.dto.ListingResponse;

import java.util.List;

/** The ignored words matched no listing with the other criteria, so the search was done without them. */
public record AiSearchResponse(
        AiCriteria criteria,
        String engine,
        boolean fallbackUsed,
        List<String> ignoredWords,
        PageResponse<ListingResponse> results
) {
}
