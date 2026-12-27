package com.darbikhir.pro.dto;

import java.util.UUID;

/** @param published false when the semsar was not verified by DarBikhir: the public page does not exist */
public record ProfessionalProfileResponse(
        UUID userId, String agencyName, String activityZone, String presentation, boolean published) {
}
