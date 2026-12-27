package com.darbikhir.verification.dto;

import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.verification.entity.SemsarApplication;

import java.util.UUID;

public record AdminApplicationResponse(
        ApplicationResponse application,
        UUID applicantId,
        String applicantName,
        String applicantEmail,
        boolean applicantSuspended
) {
    public static AdminApplicationResponse from(SemsarApplication application) {
        User applicant = application.getApplicant();
        return new AdminApplicationResponse(
                ApplicationResponse.from(application),
                applicant.getId(),
                applicant.getFullName(),
                applicant.getEmail(),
                applicant.getStatus() == UserStatus.SUSPENDED);
    }
}
