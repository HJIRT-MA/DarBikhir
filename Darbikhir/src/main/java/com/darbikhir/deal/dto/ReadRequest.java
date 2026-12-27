package com.darbikhir.deal.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

/** @param number the last entry the member has seen */
public record ReadRequest(@NotNull(message = "Number is required") @Min(0) Integer number) {
}
