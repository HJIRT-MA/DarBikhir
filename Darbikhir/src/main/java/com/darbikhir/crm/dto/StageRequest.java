package com.darbikhir.crm.dto;

import com.darbikhir.crm.entity.ProspectStage;
import jakarta.validation.constraints.NotNull;

public record StageRequest(@NotNull(message = "Stage is required") ProspectStage stage) {
}
