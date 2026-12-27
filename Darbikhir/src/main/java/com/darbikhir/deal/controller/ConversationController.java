package com.darbikhir.deal.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.deal.dto.ConversationReceipt;
import com.darbikhir.deal.dto.ConversationRequest;
import com.darbikhir.deal.dto.ConversationResponse;
import com.darbikhir.deal.dto.MessagePage;
import com.darbikhir.deal.dto.MessageRequest;
import com.darbikhir.deal.dto.MessageResponse;
import com.darbikhir.deal.dto.ReadRequest;
import com.darbikhir.deal.dto.ThreadResponse;
import com.darbikhir.deal.service.ConversationService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/conversations")
@Tag(name = "Conversations", description = "Private messages about a listing, readable by the two participants only")
public class ConversationController {

    private final ConversationService conversationService;

    public ConversationController(ConversationService conversationService) {
        this.conversationService = conversationService;
    }

    @GetMapping
    @Operation(summary = "List the caller's conversations, latest activity first")
    public PageResponse<ConversationResponse> list(
            @RequestParam(required = false) UUID listingId,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size,
            @AuthenticationPrincipal Jwt jwt) {
        return conversationService.list(listingId, page, size, jwt);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Contact the owner of a listing; one conversation per listing and seeker")
    public ConversationReceipt contact(
            @Valid @RequestBody ConversationRequest request, @AuthenticationPrincipal Jwt jwt) {
        return conversationService.contact(request, jwt);
    }

    @GetMapping("/{id}/thread")
    @Operation(summary = "Read a conversation; with 'after', only the messages that follow that number")
    public ThreadResponse thread(
            @PathVariable UUID id,
            @RequestParam(required = false) @Min(0) Integer after,
            @AuthenticationPrincipal Jwt jwt) {
        return conversationService.thread(id, after, jwt);
    }

    @GetMapping("/{id}/messages")
    @Operation(summary = "Read the messages that precede a number")
    public MessagePage olderMessages(
            @PathVariable UUID id, @RequestParam @Min(1) int before, @AuthenticationPrincipal Jwt jwt) {
        return conversationService.olderMessages(id, before, jwt);
    }

    @PostMapping("/{id}/messages")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Send a message")
    public MessageResponse send(
            @PathVariable UUID id, @Valid @RequestBody MessageRequest request, @AuthenticationPrincipal Jwt jwt) {
        return conversationService.send(id, request, jwt);
    }

    @PutMapping("/{id}/read")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Mark the conversation as read up to a number")
    public void markRead(
            @PathVariable UUID id, @Valid @RequestBody ReadRequest request, @AuthenticationPrincipal Jwt jwt) {
        conversationService.markRead(id, request.number(), jwt);
    }

    @PutMapping("/{id}/block")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Block the other participant, in every conversation and in both directions")
    public void block(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        conversationService.block(id, jwt);
    }

    @DeleteMapping("/{id}/block")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Remove the caller's own block")
    public void unblock(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        conversationService.unblock(id, jwt);
    }
}
