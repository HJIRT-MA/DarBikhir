package com.darbikhir.chat.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.Map;

/** @param values new value of each changed field, by name; an empty text clears an optional field */
public record ChatEditRequest(
        @NotNull(message = "Values are required")
        @Size(max = 20, message = "Too many values")
        Map<String, @Size(max = 5000, message = "Text must not exceed 5000 characters") String> values) {
}
