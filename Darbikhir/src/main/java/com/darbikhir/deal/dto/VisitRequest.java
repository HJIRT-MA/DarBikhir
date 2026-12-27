package com.darbikhir.deal.dto;

import jakarta.validation.constraints.Future;
import jakarta.validation.constraints.NotNull;

import java.time.Instant;

public record VisitRequest(
        @NotNull(message = "Date is required")
        @Future(message = "Date must be in the future")
        Instant scheduledAt
) {
}
