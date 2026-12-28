package com.darbikhir.explore.controller;

import com.darbikhir.explore.dto.ExploreAreaRequest;
import com.darbikhir.explore.dto.ExploreResponse;
import com.darbikhir.explore.dto.ExploreZoneResponse;
import com.darbikhir.explore.service.ExploreService;
import com.darbikhir.listing.dto.ListingSearchRequest;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springdoc.core.annotations.ParameterObject;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ModelAttribute;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/listings/explore")
@Tag(name = "Explore", description = "Published listings on a map (public)")
public class ExploreController {

    private final ExploreService exploreService;

    public ExploreController(ExploreService exploreService) {
        this.exploreService = exploreService;
    }

    @GetMapping
    @Operation(summary = "Listings of an area and the closest ones around it; sort is ignored, the closest come first")
    public ExploreResponse explore(
            @Valid @ParameterObject @ModelAttribute ExploreAreaRequest area,
            @Valid @ParameterObject @ModelAttribute ListingSearchRequest search,
            @AuthenticationPrincipal Jwt jwt) {
        return exploreService.explore(area, search, jwt);
    }

    @GetMapping("/zones")
    @Operation(summary = "Known cities, districts and landmarks, with their number of listings")
    public List<ExploreZoneResponse> zones() {
        return exploreService.zones();
    }
}
