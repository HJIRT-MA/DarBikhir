package com.darbikhir.moderation.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

/** @param note reason of the decision; when the content is hidden, its author can read it */
public record DecisionRequest(
        @NotNull(message = "Action is required")
        DecisionAction action,
        @NotBlank(message = "A written reason is required")
        @Size(max = 500, message = "Reason must not exceed 500 characters")
        String note
) {
}
