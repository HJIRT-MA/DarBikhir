package com.darbikhir.deal.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.FutureOrPresent;
import jakarta.validation.constraints.NotNull;

import java.math.BigDecimal;
import java.time.LocalDate;

public record OfferRequest(
        @NotNull(message = "Amount is required")
        @DecimalMin(value = "1", message = "Amount must be at least 1")
        @Digits(integer = 10, fraction = 2, message = "Amount is invalid")
        BigDecimal amount,

        @FutureOrPresent(message = "Date must not be in the past")
        LocalDate moveInDate
) {
}
