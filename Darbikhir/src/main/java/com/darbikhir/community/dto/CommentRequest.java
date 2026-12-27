package com.darbikhir.community.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.UUID;

public record CommentRequest(
        @NotBlank(message = "Text is required")
        @Size(max = 2000, message = "Text must not exceed 2000 characters")
        String body,
        @Schema(description = "Comment being answered; it must not be a reply itself. Ignored when editing.")
        UUID parentId
) {
}
