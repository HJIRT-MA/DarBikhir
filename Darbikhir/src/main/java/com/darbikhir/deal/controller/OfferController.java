package com.darbikhir.deal.controller;

import com.darbikhir.deal.dto.OfferRequest;
import com.darbikhir.deal.dto.OfferResponse;
import com.darbikhir.deal.service.OfferService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/conversations/{conversationId}/offers")
@Tag(name = "Offers", description = "Negotiation inside a conversation. Accepting an offer is not signing a lease")
public class OfferController {

    private final OfferService offerService;

    public OfferController(OfferService offerService) {
        this.offerService = offerService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Propose an offer; one pending offer per conversation")
    public OfferResponse propose(
            @PathVariable UUID conversationId,
            @Valid @RequestBody OfferRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return offerService.propose(conversationId, request, jwt);
    }

    @PostMapping("/{offerId}/accept")
    @Operation(summary = "Accept a received offer; it does not replace a lease")
    public OfferResponse accept(
            @PathVariable UUID conversationId, @PathVariable UUID offerId, @AuthenticationPrincipal Jwt jwt) {
        return offerService.accept(conversationId, offerId, jwt);
    }

    @PostMapping("/{offerId}/refuse")
    @Operation(summary = "Refuse a received offer")
    public OfferResponse refuse(
            @PathVariable UUID conversationId, @PathVariable UUID offerId, @AuthenticationPrincipal Jwt jwt) {
        return offerService.refuse(conversationId, offerId, jwt);
    }

    @PostMapping("/{offerId}/cancel")
    @Operation(summary = "Withdraw one's own offer")
    public OfferResponse cancel(
            @PathVariable UUID conversationId, @PathVariable UUID offerId, @AuthenticationPrincipal Jwt jwt) {
        return offerService.cancel(conversationId, offerId, jwt);
    }

    @PostMapping("/{offerId}/counter")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Answer a received offer with another one, linked to it")
    public OfferResponse counter(
            @PathVariable UUID conversationId,
            @PathVariable UUID offerId,
            @Valid @RequestBody OfferRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return offerService.counter(conversationId, offerId, request, jwt);
    }
}
