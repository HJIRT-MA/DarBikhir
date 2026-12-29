package com.darbikhir.community.dto;

import com.darbikhir.community.entity.PostTag;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.UUID;

/** Images are sent afterwards, one by one. */
public record PostRequest(
        @NotBlank(message = "Title is required")
        @Size(min = 5, max = 180, message = "Title must be between 5 and 180 characters")
        String title,

        @NotBlank(message = "Text is required")
        @Size(max = 5000, message = "Text must not exceed 5000 characters")
        String body,

        PostTag tag,

        @Schema(description = "Complete http or https address")
        @Size(max = 500, message = "Link must not exceed 500 characters")
        String linkUrl,

        @Schema(description = "Published listing shown under the post")
        UUID listingId
) {
}
