package com.darbikhir.crm.repository;

import com.darbikhir.crm.entity.Prospect;
import com.darbikhir.crm.entity.ProspectStage;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Every query names the semsar, so nobody reaches the prospects of somebody else. */
public interface ProspectRepository extends JpaRepository<Prospect, UUID> {

    @Query(value = """
            select p from Prospect p left join fetch p.listing
            where p.semsarId = :semsarId and p.stage = :stage order by p.updatedAt desc, p.id
            """, countQuery = "select count(p.id) from Prospect p where p.semsarId = :semsarId and p.stage = :stage")
    Page<Prospect> findMine(
            @Param("semsarId") UUID semsarId, @Param("stage") ProspectStage stage, Pageable pageable);

    Optional<Prospect> findByIdAndSemsarId(UUID id, UUID semsarId);

    @Query("select p.stage as stage, count(p.id) as total from Prospect p where p.semsarId = :semsarId group by p.stage")
    List<StageCount> countByStage(@Param("semsarId") UUID semsarId);

    interface StageCount {
        ProspectStage getStage();

        long getTotal();
    }
}
