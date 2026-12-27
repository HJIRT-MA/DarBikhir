package com.darbikhir.ai.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Natural-language search sentence submitted to DarAI. */
public record AiSearchRequest(
        @NotBlank(message = "Search sentence is required")
        @Size(min = 2, max = 300, message = "Search sentence must be between 2 and 300 characters")
        String query,

        @Min(value = 0, message = "Page cannot be negative")
        Integer page,

        @Min(value = 1, message = "Page size must be at least 1")
        @Max(value = 50, message = "Page size must not exceed 50")
        Integer size
) {
}
