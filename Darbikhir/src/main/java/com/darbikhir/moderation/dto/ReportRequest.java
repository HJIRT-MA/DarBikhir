package com.darbikhir.moderation.dto;

import com.darbikhir.moderation.entity.ReportReason;
import com.darbikhir.moderation.entity.ReportTargetType;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.util.StringUtils;

import java.util.UUID;

public record ReportRequest(
        @NotNull(message = "Target type is required")
        ReportTargetType targetType,
        @NotNull(message = "Target is required")
        UUID targetId,
        @NotNull(message = "Reason is required")
        ReportReason reason,
        @Size(max = 500, message = "Details must not exceed 500 characters")
        String details
) {
    @Schema(hidden = true)
    @AssertTrue(message = "Details are required for this reason")
    public boolean isDetailsPresentWhenNeeded() {
        return reason != ReportReason.OTHER || StringUtils.hasText(details);
    }
}
