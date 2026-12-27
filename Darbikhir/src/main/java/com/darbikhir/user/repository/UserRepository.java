package com.darbikhir.user.repository;

import com.darbikhir.security.AppRole;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserRepository extends JpaRepository<User, UUID> {

    Optional<User> findByKeycloakId(String keycloakId);

    @Query("select u.status from User u where u.keycloakId = :keycloakId")
    Optional<UserStatus> findStatusByKeycloakId(@Param("keycloakId") String keycloakId);

    @Query("select r from User u join u.grantedRoles r where u.keycloakId = :keycloakId")
    List<AppRole> findGrantedRolesByKeycloakId(@Param("keycloakId") String keycloakId);

    /**
     * Creates the account unless a simultaneous request already did.
     *
     * @return 1 when the account was created, 0 when it already existed
     */
    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO users (id, keycloak_id, full_name, email, status, created_at, updated_at)
            VALUES (:id, :keycloakId, :fullName, CAST(:email AS VARCHAR(255)), 'ACTIVE', :now, :now)
            ON CONFLICT DO NOTHING
            """)
    int insertIfAbsent(
            @Param("id") UUID id,
            @Param("keycloakId") String keycloakId,
            @Param("fullName") String fullName,
            @Param("email") String email,
            @Param("now") Instant now);

    /**
     * @return 1 when the role was granted, 0 when the user already had it
     */
    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO user_granted_roles (user_id, role_name) VALUES (:userId, :roleName)
            ON CONFLICT DO NOTHING
            """)
    int grantRoleIfAbsent(@Param("userId") UUID userId, @Param("roleName") String roleName);

    @Modifying
    @Query(nativeQuery = true,
            value = "DELETE FROM user_granted_roles WHERE user_id = :userId AND role_name = :roleName")
    int revokeRole(@Param("userId") UUID userId, @Param("roleName") String roleName);
}
