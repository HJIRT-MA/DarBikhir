package com.darbikhir.pro.repository;

import com.darbikhir.pro.entity.ProfessionalProfile;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.UUID;

public interface ProfessionalProfileRepository extends JpaRepository<ProfessionalProfile, UUID> {

    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO professional_profiles (user_id, updated_at) VALUES (:userId, :now)
            ON CONFLICT DO NOTHING
            """)
    void insertIfAbsent(@Param("userId") UUID userId, @Param("now") Instant now);
}
