package com.darbikhir.deal.dto;

import com.darbikhir.deal.entity.Visit;
import com.darbikhir.deal.entity.VisitStatus;

import java.time.Instant;
import java.util.UUID;

public record VisitResponse(
        UUID id, int number, boolean mine, Instant scheduledAt, VisitStatus status, Instant createdAt) {

    public static VisitResponse from(Visit visit, UUID viewerId) {
        return new VisitResponse(
                visit.getId(),
                visit.getEntryNumber(),
                visit.isFrom(viewerId),
                visit.getScheduledAt(),
                visit.getStatus(),
                visit.getCreatedAt());
    }
}
