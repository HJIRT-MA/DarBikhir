package com.darbikhir.ai.dto;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.listing.dto.ListingResponse;

public record AiSearchResponse(
        AiCriteria criteria,
        String engine,
        boolean fallbackUsed,
        PageResponse<ListingResponse> results
) {
}
