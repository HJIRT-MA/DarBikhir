package com.darbikhir.verification.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

/** @param reason required to refuse, ignored to approve */
public record ApplicationDecisionRequest(
        @NotNull(message = "Decision is required")
        Boolean approved,

        @Size(max = 500, message = "Reason must not exceed 500 characters")
        String reason
) {
}
