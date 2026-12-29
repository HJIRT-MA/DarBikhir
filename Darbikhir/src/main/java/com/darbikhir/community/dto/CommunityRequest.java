package com.darbikhir.community.dto;

import com.darbikhir.community.entity.CommunityKind;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record CommunityRequest(
        @NotNull(message = "Kind is required")
        CommunityKind kind,

        @Schema(description = "Cannot be changed later. For a district, add its city: Agdal, Rabat")
        @NotBlank(message = "Name is required")
        @Size(min = 3, max = 60, message = "Name must be between 3 and 60 characters")
        String name,

        @NotBlank(message = "Description is required")
        @Size(min = 10, max = 255, message = "Description must be between 10 and 255 characters")
        String description,

        @Size(max = 2000, message = "Rules must not exceed 2000 characters")
        String rules
) {
}
