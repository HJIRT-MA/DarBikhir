package com.darbikhir.verification.dto;

import com.darbikhir.verification.entity.ProofType;
import jakarta.validation.constraints.NotNull;

public record SubmitRequest(@NotNull(message = "Type of professional proof is required") ProofType proofType) {
}
