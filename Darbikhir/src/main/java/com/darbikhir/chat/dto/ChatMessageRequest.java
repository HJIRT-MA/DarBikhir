package com.darbikhir.chat.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.UUID;

public record ChatMessageRequest(
        @Schema(description = "Conversation to continue; empty to start a new one")
        UUID conversationId,

        @NotBlank(message = "Text is required")
        @Size(max = 500, message = "Text must not exceed 500 characters")
        String text,

        @Schema(description = "True for a suggested answer of the application: it does not change the language")
        Boolean suggested
) {
}
