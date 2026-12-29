package com.darbikhir.community.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** @param reason shown to the member concerned */
public record ReasonRequest(
        @NotBlank(message = "A written reason is required")
        @Size(max = 500, message = "Reason must not exceed 500 characters")
        String reason
) {
}
