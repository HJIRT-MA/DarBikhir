package com.darbikhir.moderation.repository;

import com.darbikhir.moderation.entity.Report;
import com.darbikhir.moderation.entity.ReportStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.UUID;

public interface ReportRepository extends JpaRepository<Report, UUID> {

    boolean existsByOpenKey(String openKey);

    /** Oldest first. A comment erased by its author has nothing left to judge. */
    @Query("""
            select r from Report r join fetch r.reporter left join r.comment c
            where r.status = com.darbikhir.moderation.entity.ReportStatus.OPEN and c.deletedAt is null
            order by r.createdAt, r.id
            """)
    Page<Report> findOpen(Pageable pageable);

    /** The same list for one community, without what is already hidden: an administrator decides about it. */
    @Query(value = """
            select r from Report r left join r.post p left join r.comment c left join c.post cp
            where r.status = com.darbikhir.moderation.entity.ReportStatus.OPEN
              and (p.community.slug = :slug or cp.community.slug = :slug)
              and p.hiddenAt is null and c.hiddenAt is null and cp.hiddenAt is null and c.deletedAt is null
            order by r.createdAt, r.id
            """)
    Page<Report> findOpenIn(@Param("slug") String slug, Pageable pageable);

    @Query("""
            select count(r.id) > 0 from Report r
            where r.status = com.darbikhir.moderation.entity.ReportStatus.OPEN
              and r.reason = com.darbikhir.moderation.entity.ReportReason.FRAUD
              and coalesce(r.post.id, r.comment.id) = :targetId
            """)
    boolean isReportedAsFraud(@Param("targetId") UUID targetId);

    /** A member has at most one open report per post, so this counts members. Suspended ones do not count. */
    @Query("""
            select count(r.id) from Report r
            where r.post.id = :postId and r.status = com.darbikhir.moderation.entity.ReportStatus.OPEN
              and r.reporter.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            """)
    long countOpenOnPost(@Param("postId") UUID postId);

    /**
     * Settles all the open reports about the same content. When two moderators decide at once,
     * the second one finds no open report.
     *
     * @return the number of settled reports
     */
    @Modifying
    @Query("""
            update Report r set r.status = :status, r.openKey = null, r.decidedBy = :moderatorId,
                r.decidedAt = :now, r.decisionNote = :note
            where r.status = com.darbikhir.moderation.entity.ReportStatus.OPEN
              and coalesce(r.post.id, r.comment.id, r.listing.id) = :targetId
            """)
    int settle(
            @Param("targetId") UUID targetId,
            @Param("status") ReportStatus status,
            @Param("moderatorId") UUID moderatorId,
            @Param("note") String note,
            @Param("now") Instant now);
}
