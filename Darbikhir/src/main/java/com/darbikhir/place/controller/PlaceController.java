package com.darbikhir.place.controller;

import com.darbikhir.place.dto.PlaceSearchRequest;
import com.darbikhir.place.dto.PlaceSearchResponse;
import com.darbikhir.place.service.PlaceSearchService;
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

@RestController
@RequestMapping("/api/v1/places")
@Tag(name = "Places", description = "Real places of Morocco, for signed-in members")
public class PlaceController {

    private final PlaceSearchService placeSearchService;

    public PlaceController(PlaceSearchService placeSearchService) {
        this.placeSearchService = placeSearchService;
    }

    @GetMapping("/search")
    @Operation(summary = "Find a school, an office, a street or any place by its name, while it is typed")
    public PlaceSearchResponse search(
            @Valid @ParameterObject @ModelAttribute PlaceSearchRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return placeSearchService.search(request, jwt);
    }
}
