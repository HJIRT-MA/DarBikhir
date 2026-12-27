package com.darbikhir.ai.controller;

import com.darbikhir.ai.dto.AiSearchRequest;
import com.darbikhir.ai.dto.AiSearchResponse;
import com.darbikhir.ai.service.AiSearchService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/ai")
@Tag(name = "DarAI", description = "Natural-language search over published listings for signed-in members")
public class AiSearchController {

    private final AiSearchService aiSearchService;

    public AiSearchController(AiSearchService aiSearchService) {
        this.aiSearchService = aiSearchService;
    }

    @PostMapping("/search")
    @Operation(summary = "Translate a natural-language sentence into search filters and return matching listings")
    public AiSearchResponse search(
            @Valid @RequestBody AiSearchRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return aiSearchService.search(request, jwt);
    }
}
