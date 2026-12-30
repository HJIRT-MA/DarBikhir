package com.darbikhir.chat.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Size;

public record ChatDecisionRequest(
        boolean accepted,

        @Schema(description = "Message to the owner as corrected by the member; empty to keep the proposed one")
        @Size(max = 2000, message = "Text must not exceed 2000 characters")
        String message
) {
}
