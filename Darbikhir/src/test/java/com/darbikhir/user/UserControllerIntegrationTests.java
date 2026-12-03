package com.darbikhir.user;

import com.darbikhir.support.TestJwtSupport;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(TestJwtSupport.class)
class UserControllerIntegrationTests {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private UserRepository userRepository;

    @Test
    void userCanFetchAndProvisionOwnProfile() throws Exception {
        String token = TestJwtSupport.createToken(
                "kc-profile-1", "amina@darbikhir.ma", "Amina El Fassi", List.of("USER"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.keycloakId").value("kc-profile-1"))
                .andExpect(jsonPath("$.fullName").value("Amina El Fassi"))
                .andExpect(jsonPath("$.email").value("amina@darbikhir.ma"))
                .andExpect(jsonPath("$.status").value("ACTIVE"))
                .andExpect(jsonPath("$.roles[0]").value("USER"));
    }

    @Test
    void userCanUpdateOwnProfileButCannotModifyProtectedFields() throws Exception {
        String token = TestJwtSupport.createToken(
                "kc-profile-2", "youssef@darbikhir.ma", "Youssef Bennani", List.of("USER"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());

        String payload = """
                {
                  "fullName": "Youssef B. Updated",
                  "phone": "+212600112233",
                  "city": "Casablanca",
                  "keycloakId": "hijacked-id",
                  "status": "SUSPENDED",
                  "roles": ["ADMIN", "SEMSAR"]
                }
                """;

        mockMvc.perform(put("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(payload))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.keycloakId").value("kc-profile-2"))
                .andExpect(jsonPath("$.fullName").value("Youssef B. Updated"))
                .andExpect(jsonPath("$.phone").value("+212600112233"))
                .andExpect(jsonPath("$.city").value("Casablanca"))
                .andExpect(jsonPath("$.status").value("ACTIVE"))
                .andExpect(jsonPath("$.roles[0]").value("USER"));
    }

    @Test
    void publicProfileDoesNotExposePrivateInformation() throws Exception {
        String token = TestJwtSupport.createToken(
                "kc-profile-3", "private@darbikhir.ma", "Salma Idrissi", List.of("OWNER"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk());

        User user = userRepository.findByKeycloakId("kc-profile-3").orElseThrow();

        mockMvc.perform(get("/api/v1/users/{id}/public-profile", user.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(user.getId().toString()))
                .andExpect(jsonPath("$.fullName").value("Salma Idrissi"))
                .andExpect(jsonPath("$.email").doesNotExist())
                .andExpect(jsonPath("$.phone").doesNotExist())
                .andExpect(jsonPath("$.keycloakId").doesNotExist());
    }

    @Test
    void adminCanSuspendAndReactivateUserAndSuspendedUserIsBlockedFromMutations() throws Exception {
        String userToken = TestJwtSupport.createToken(
                "kc-suspend-target", "target@darbikhir.ma", "Target User", List.of("USER"));
        String adminToken = TestJwtSupport.createToken(
                "kc-admin-suspend", "admin-s@darbikhir.ma", "Admin S", List.of("ADMIN"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + userToken))
                .andExpect(status().isOk());

        User target = userRepository.findByKeycloakId("kc-suspend-target").orElseThrow();

        mockMvc.perform(patch("/api/v1/admin/users/{id}/status", target.getId())
                        .header("Authorization", "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"SUSPENDED\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("SUSPENDED"));

        assertThat(userRepository.findById(target.getId()).orElseThrow().getStatus())
                .isEqualTo(UserStatus.SUSPENDED);

        mockMvc.perform(put("/api/v1/users/me")
                        .header("Authorization", "Bearer " + userToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fullName\":\"Should Fail\"}"))
                .andExpect(status().isForbidden());

        mockMvc.perform(patch("/api/v1/admin/users/{id}/status", target.getId())
                        .header("Authorization", "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"ACTIVE\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ACTIVE"));
    }
}
