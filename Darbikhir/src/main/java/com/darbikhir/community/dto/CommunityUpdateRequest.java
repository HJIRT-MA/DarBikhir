package com.darbikhir.community.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record CommunityUpdateRequest(
        @NotBlank(message = "Description is required")
        @Size(min = 10, max = 255, message = "Description must be between 10 and 255 characters")
        String description,

        @Size(max = 2000, message = "Rules must not exceed 2000 characters")
        String rules
) {
}
