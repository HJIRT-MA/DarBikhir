package com.darbikhir.verification.dto;

/**
 * @param application   the open application or the latest one; null when there is none
 * @param canApply      whether a new application can be started
 * @param retentionDays how long the files are kept after the decision
 */
public record MyApplicationResponse(ApplicationResponse application, boolean canApply, long retentionDays) {
}
