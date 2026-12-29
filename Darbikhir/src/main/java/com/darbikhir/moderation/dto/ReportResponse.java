package com.darbikhir.moderation.dto;

import com.darbikhir.moderation.entity.Report;
import com.darbikhir.moderation.entity.ReportReason;
import com.darbikhir.moderation.entity.ReportTargetType;
import com.darbikhir.user.entity.User;

import java.time.Instant;
import java.util.UUID;

/** For moderators only. The reporter is named to the administrators, not to the moderators of a community. */
public record ReportResponse(
        UUID id,
        ReportTargetType targetType,
        UUID targetId,
        String targetTitle,
        String targetText,
        UUID targetAuthorId,
        String targetAuthorName,
        boolean targetHiddenAutomatically,
        ReportReason reason,
        String details,
        String reporterName,
        Instant createdAt
) {
    public static ReportResponse from(Report report) {
        return of(report, report.getReporter().getFullName());
    }

    public static ReportResponse anonymous(Report report) {
        return of(report, null);
    }

    private static ReportResponse of(Report report, String reporterName) {
        return switch (report.getTargetType()) {
            case POST -> of(report, report.getPost().getTitle(), report.getPost().getBody(),
                    report.getPost().getAuthor(), reporterName);
            case COMMENT -> of(report, report.getComment().getPost().getTitle(), report.getComment().getBody(),
                    report.getComment().getAuthor(), reporterName);
            case LISTING -> of(report, report.getListing().getTitle(), report.getListing().getDescription(),
                    report.getListing().getOwner(), reporterName);
        };
    }

    private static ReportResponse of(Report report, String title, String text, User author, String reporterName) {
        return new ReportResponse(
                report.getId(),
                report.getTargetType(),
                report.getTargetId(),
                title,
                text,
                author.getId(),
                author.getFullName(),
                report.isTargetHiddenAutomatically(),
                report.getReason(),
                report.getDetails(),
                reporterName,
                report.getCreatedAt());
    }
}
