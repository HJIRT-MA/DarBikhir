package com.darbikhir.deal.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.UUID;

public record ConversationRequest(
        @NotNull(message = "Listing is required")
        UUID listingId,

        @NotBlank(message = "Text is required")
        @Size(max = 2000, message = "Text must not exceed 2000 characters")
        String message
) {
}
