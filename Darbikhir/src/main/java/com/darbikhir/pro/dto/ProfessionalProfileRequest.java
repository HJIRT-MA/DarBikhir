package com.darbikhir.pro.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ProfessionalProfileRequest(
        @Size(max = 120, message = "Agency name must not exceed 120 characters")
        String agencyName,

        @NotBlank(message = "Activity zone is required")
        @Size(max = 200, message = "Activity zone must not exceed 200 characters")
        String activityZone,

        @NotBlank(message = "Presentation is required")
        @Size(max = 1000, message = "Presentation must not exceed 1000 characters")
        String presentation
) {
}
