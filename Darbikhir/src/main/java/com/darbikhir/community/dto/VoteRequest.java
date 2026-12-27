package com.darbikhir.community.dto;

import jakarta.validation.constraints.NotNull;

public record VoteRequest(@NotNull(message = "Direction is required") VoteDirection direction) {
}
