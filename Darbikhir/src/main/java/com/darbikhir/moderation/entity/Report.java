package com.darbikhir.moderation.entity;

import com.darbikhir.community.entity.Comment;
import com.darbikhir.community.entity.Post;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.user.entity.User;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.UUID;

/** A report about exactly one post, comment or listing. Decisions are written by the repository. */
@Entity
@Table(name = "reports")
public class Report {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "reporter_id", nullable = false, updatable = false)
    private User reporter;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "post_id", updatable = false)
    private Post post;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "comment_id", updatable = false)
    private Comment comment;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "listing_id", updatable = false)
    private Listing listing;

    @Enumerated(EnumType.STRING)
    @Column(name = "reason", nullable = false, updatable = false, length = 24)
    private ReportReason reason;

    @Column(name = "details", updatable = false, length = 500)
    private String details;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private ReportStatus status = ReportStatus.OPEN;

    /** Unique while the report is open, null once it is settled. */
    @Column(name = "open_key", unique = true, length = 100)
    private String openKey;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "decided_by")
    private UUID decidedBy;

    @Column(name = "decided_at")
    private Instant decidedAt;

    @Column(name = "decision_note", length = 500)
    private String decisionNote;

    protected Report() {
    }

    private Report(User reporter, UUID targetId, ReportReason reason, String details) {
        this.reporter = reporter;
        this.reason = reason;
        this.details = details;
        this.openKey = openKey(targetId, reporter.getId());
    }

    public static Report ofPost(Post post, User reporter, ReportReason reason, String details) {
        Report report = new Report(reporter, post.getId(), reason, details);
        report.post = post;
        return report;
    }

    public static Report ofComment(Comment comment, User reporter, ReportReason reason, String details) {
        Report report = new Report(reporter, comment.getId(), reason, details);
        report.comment = comment;
        return report;
    }

    public static Report ofListing(Listing listing, User reporter, ReportReason reason, String details) {
        Report report = new Report(reporter, listing.getId(), reason, details);
        report.listing = listing;
        return report;
    }

    public static String openKey(UUID targetId, UUID reporterId) {
        return targetId + ":" + reporterId;
    }

    @PrePersist
    protected void onCreate() {
        this.createdAt = Instant.now();
    }

    public ReportTargetType getTargetType() {
        if (post != null) {
            return ReportTargetType.POST;
        }
        return comment != null ? ReportTargetType.COMMENT : ReportTargetType.LISTING;
    }

    public UUID getTargetId() {
        return switch (getTargetType()) {
            case POST -> post.getId();
            case COMMENT -> comment.getId();
            case LISTING -> listing.getId();
        };
    }

    /** @return the community of the reported post or comment, null for a listing */
    public String getCommunitySlug() {
        Post reported = comment != null ? comment.getPost() : post;
        return reported == null ? null : reported.getCommunity().getSlug();
    }

    public boolean isTargetWrittenBy(UUID userId) {
        return switch (getTargetType()) {
            case POST -> post.isWrittenBy(userId);
            case COMMENT -> comment.isWrittenBy(userId);
            case LISTING -> listing.isOwnedBy(userId);
        };
    }

    public boolean isTargetHidden() {
        return switch (getTargetType()) {
            case POST -> post.isHidden();
            case COMMENT -> comment.isHidden() || comment.getPost().isHidden();
            case LISTING -> listing.isHidden();
        };
    }

    /** Decision of a moderator of the community, for a post or a comment. */
    public void hideTargetByCommunity(String moderatorReason) {
        if (post != null) {
            post.hideByCommunity(moderatorReason);
        } else {
            comment.hideByCommunity(moderatorReason);
        }
    }

    public void hideTarget(String moderatorReason) {
        switch (getTargetType()) {
            case POST -> post.hide(moderatorReason);
            case COMMENT -> comment.hide(moderatorReason);
            case LISTING -> listing.hide(moderatorReason);
        }
    }

    /** True for a post hidden because of its number of reports, still waiting for a decision. */
    public boolean isTargetHiddenAutomatically() {
        return post != null && post.isHiddenAutomatically();
    }

    public boolean isOpen() {
        return status == ReportStatus.OPEN;
    }

    public UUID getId() {
        return id;
    }

    public User getReporter() {
        return reporter;
    }

    public Post getPost() {
        return post;
    }

    public Comment getComment() {
        return comment;
    }

    public Listing getListing() {
        return listing;
    }

    public ReportReason getReason() {
        return reason;
    }

    public String getDetails() {
        return details;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
