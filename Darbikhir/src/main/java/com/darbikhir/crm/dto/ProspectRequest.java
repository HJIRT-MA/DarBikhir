package com.darbikhir.crm.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.util.UUID;

/**
 * @param listingId      one of the semsar's own listings, or null
 * @param conversationId a conversation the semsar takes part in, or null
 */
public record ProspectRequest(
        @NotBlank(message = "Name is required")
        @Size(max = 120, message = "Name must not exceed 120 characters")
        String name,

        @Pattern(regexp = "^[+0-9 ().-]{0,32}$", message = "Phone number is invalid")
        String phone,

        @Size(max = 2000, message = "Notes must not exceed 2000 characters")
        String notes,

        UUID listingId,
        UUID conversationId
) {
}
