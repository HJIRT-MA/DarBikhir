package com.darbikhir.moderation.dto;

/** @param settledReports open reports about the same content, closed by this decision */
public record DecisionResponse(int settledReports) {
}
