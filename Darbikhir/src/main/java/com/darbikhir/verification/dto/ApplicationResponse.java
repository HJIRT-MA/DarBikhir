package com.darbikhir.verification.dto;

import com.darbikhir.verification.entity.ApplicationStatus;
import com.darbikhir.verification.entity.ProofType;
import com.darbikhir.verification.entity.SemsarApplication;

import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;

/**
 * @param reason             why it was refused, or the approval withdrawn
 * @param documentsDeletedAt when the files are deleted; null before the decision
 */
public record ApplicationResponse(
        UUID id,
        ApplicationStatus status,
        ProofType proofType,
        String reason,
        Instant submittedAt,
        Instant decidedAt,
        Instant documentsDeletedAt,
        List<DocumentResponse> documents
) {
    public static ApplicationResponse from(SemsarApplication application) {
        return new ApplicationResponse(
                application.getId(),
                application.getStatus(),
                application.getProofType(),
                application.getReason(),
                application.getSubmittedAt(),
                application.getDecidedAt(),
                application.getPurgeAt(),
                application.getDocuments().stream()
                        .map(DocumentResponse::from)
                        .sorted(Comparator.comparing(DocumentResponse::kind))
                        .toList());
    }
}
