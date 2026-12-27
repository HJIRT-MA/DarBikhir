package com.darbikhir.deal.controller;

import com.darbikhir.deal.dto.VisitRequest;
import com.darbikhir.deal.dto.VisitResponse;
import com.darbikhir.deal.service.VisitService;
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
@RequestMapping("/api/v1/conversations/{conversationId}/visits")
@Tag(name = "Visits", description = "Visits planned inside a conversation")
public class VisitController {

    private final VisitService visitService;

    public VisitController(VisitService visitService) {
        this.visitService = visitService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Propose a date")
    public VisitResponse propose(
            @PathVariable UUID conversationId,
            @Valid @RequestBody VisitRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return visitService.propose(conversationId, request, jwt);
    }

    @PostMapping("/{visitId}/confirm")
    @Operation(summary = "Confirm a date proposed by the other participant")
    public VisitResponse confirm(
            @PathVariable UUID conversationId, @PathVariable UUID visitId, @AuthenticationPrincipal Jwt jwt) {
        return visitService.confirm(conversationId, visitId, jwt);
    }

    @PostMapping("/{visitId}/cancel")
    @Operation(summary = "Decline or cancel a visit")
    public VisitResponse cancel(
            @PathVariable UUID conversationId, @PathVariable UUID visitId, @AuthenticationPrincipal Jwt jwt) {
        return visitService.cancel(conversationId, visitId, jwt);
    }
}
