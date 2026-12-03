package com.darbikhir.user.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record UpdateUserProfileRequest(
        @NotBlank(message = "Full name is required")
        @Size(min = 2, max = 150, message = "Full name must be between 2 and 150 characters")
        String fullName,

        @Size(max = 32, message = "Phone number must not exceed 32 characters")
        @Pattern(regexp = "^$|^[+0-9 ()-]{6,32}$", message = "Phone number format is invalid")
        String phone,

        @Size(max = 100, message = "City must not exceed 100 characters")
        String city
) {
}
