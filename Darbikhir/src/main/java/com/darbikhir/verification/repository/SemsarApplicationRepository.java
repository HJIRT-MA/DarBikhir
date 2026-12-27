package com.darbikhir.verification.repository;

import com.darbikhir.verification.entity.ApplicationStatus;
import com.darbikhir.verification.entity.SemsarApplication;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Limit;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SemsarApplicationRepository extends JpaRepository<SemsarApplication, UUID> {

    boolean existsByOpenKey(UUID applicantId);

    /** The open application first, then the latest one. */
    @Query("""
            select a from SemsarApplication a where a.applicant.id = :applicantId
            order by case when a.openKey is not null then 0 else 1 end, a.createdAt desc, a.id
            """)
    List<SemsarApplication> findLatest(@Param("applicantId") UUID applicantId, Limit limit);

    /** Keeps the row locked until the end of the transaction. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from SemsarApplication a where a.id = :id")
    Optional<SemsarApplication> findLocked(@Param("id") UUID id);

    @Query(value = """
            select a from SemsarApplication a join fetch a.applicant
            where a.status = :status order by a.submittedAt, a.id
            """, countQuery = "select count(a.id) from SemsarApplication a where a.status = :status")
    Page<SemsarApplication> findByStatus(@Param("status") ApplicationStatus status, Pageable pageable);

    /** Approval that is still valid, if any. */
    @Query("""
            select a from SemsarApplication a where a.applicant.id = :userId
              and a.status = com.darbikhir.verification.entity.ApplicationStatus.APPROVED
            order by a.decidedAt desc
            """)
    List<SemsarApplication> findApprovals(@Param("userId") UUID userId, Limit limit);

    @Query("""
            select a from SemsarApplication a where a.purgeAt <= :now
              and exists (select d.id from SemsarDocument d where d.application = a and d.storageKey is not null)
            """)
    List<SemsarApplication> findWithFilesToPurge(@Param("now") Instant now);

    @Query("""
            select a from SemsarApplication a
            where a.status = com.darbikhir.verification.entity.ApplicationStatus.DRAFT and a.updatedAt <= :before
            """)
    List<SemsarApplication> findAbandonedDrafts(@Param("before") Instant before);
}
