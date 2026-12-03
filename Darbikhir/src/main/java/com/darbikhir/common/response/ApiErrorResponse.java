package com.darbikhir.common.response;

import java.time.Instant;
import java.util.List;

public record ApiErrorResponse(
        Instant timestamp,
        int status,
        String error,
        String message,
        List<String> details,
        String path
) {
    public static ApiErrorResponse of(int status, String error, String message, List<String> details, String path) {
        return new ApiErrorResponse(
                Instant.now(),
                status,
                error,
                message,
                details == null ? List.of() : List.copyOf(details),
                path
        );
    }
}
