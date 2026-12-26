package com.darbikhir.user;

import com.darbikhir.support.TestJwtSupport;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Account suspension, audit trail, role activation, first-login concurrency and HTTP error codes.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(TestJwtSupport.class)
@ExtendWith(OutputCaptureExtension.class)
class AccountSecurityIntegrationTests {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private UserRepository userRepository;

    @Test
    void suspendedAdminLosesAccessToAdminEndpoints() throws Exception {
        String token = token("kc-suspended-admin", "ADMIN");
        provision(token);
        setStatus("kc-suspended-admin", UserStatus.SUSPENDED);

        mockMvc.perform(get("/api/v1/admin/users").header("Authorization", token))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error").value("ACCOUNT_SUSPENDED"));
    }

    @Test
    void suspendedUserCanOnlyReadOwnProfileAndPublicData(CapturedOutput output) throws Exception {
        String token = token("kc-suspended-user", "USER");
        provision(token);
        setStatus("kc-suspended-user", UserStatus.SUSPENDED);

        // The app needs this call to tell the user that the account is suspended.
        mockMvc.perform(get("/api/v1/users/me").header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("SUSPENDED"));
        mockMvc.perform(put("/api/v1/users/me").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fullName\":\"Should Fail\"}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error").value("ACCOUNT_SUSPENDED"));
        mockMvc.perform(post("/api/v1/users/me/roles/owner").header("Authorization", token))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error").value("ACCOUNT_SUSPENDED"));

        assertThat(output.getOut())
                .contains("SECURITY_AUDIT event=SUSPENDED_USER_BLOCKED subject=kc-suspended-user");
    }

    @Test
    void statusChangesAreAuditedWithActorAndTarget(CapturedOutput output) throws Exception {
        String admin = token("kc-audit-admin", "ADMIN");
        provision(token("kc-audit-target", "USER"));
        User target = userRepository.findByKeycloakId("kc-audit-target").orElseThrow();

        changeStatus(admin, target, "SUSPENDED").andExpect(status().isOk());

        assertThat(output.getOut()).contains(
                "SECURITY_AUDIT event=USER_STATUS_CHANGED actor=kc-audit-admin userId=" + target.getId()
                        + " from=ACTIVE to=SUSPENDED");
    }

    @Test
    void adminCannotSuspendOwnAccount() throws Exception {
        String admin = token("kc-self-admin", "ADMIN");
        provision(admin);
        User self = userRepository.findByKeycloakId("kc-self-admin").orElseThrow();

        changeStatus(admin, self, "SUSPENDED")
                .andExpect(status().is(422))
                .andExpect(jsonPath("$.error").value("BUSINESS_RULE_VIOLATION"));
        assertThat(userRepository.findById(self.getId()).orElseThrow().getStatus()).isEqualTo(UserStatus.ACTIVE);
    }

    @Test
    void userCanBecomeOwnerAndKeepsTheRoleOnNextRequests(CapturedOutput output) throws Exception {
        String token = token("kc-future-owner", "USER");

        mockMvc.perform(post("/api/v1/users/me/roles/owner").header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.roles", containsInAnyOrder("USER", "OWNER")));
        // Asking twice is harmless.
        mockMvc.perform(post("/api/v1/users/me/roles/owner").header("Authorization", token))
                .andExpect(status().isOk());

        // Same token: the role comes from the database, no new login is required.
        mockMvc.perform(get("/api/v1/users/me").header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.roles", containsInAnyOrder("USER", "OWNER")));
        mockMvc.perform(get("/api/v1/admin/users").header("Authorization", token))
                .andExpect(status().isForbidden());

        assertThat(output.getOut()).containsOnlyOnce("SECURITY_AUDIT event=ROLE_GRANTED");
    }

    @Test
    void privilegedRolesCannotBeSelfAssigned() throws Exception {
        String token = token("kc-role-grabber", "USER");

        for (String role : List.of("admin", "semsar")) {
            mockMvc.perform(post("/api/v1/users/me/roles/" + role).header("Authorization", token))
                    .andExpect(status().isNotFound());
        }
        mockMvc.perform(post("/api/v1/users/me/roles/owner"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void simultaneousFirstLoginsCreateOneAccountWithoutError() throws Exception {
        int clients = 8;
        for (int round = 0; round < 5; round++) {
            String subject = "kc-first-login-" + round;
            String token = token(subject, "USER");
            CountDownLatch start = new CountDownLatch(1);
            List<Future<Integer>> results = new ArrayList<>();
            try (ExecutorService pool = Executors.newFixedThreadPool(clients)) {
                for (int i = 0; i < clients; i++) {
                    results.add(pool.submit(() -> {
                        start.await();
                        return mockMvc.perform(get("/api/v1/users/me").header("Authorization", token))
                                .andReturn().getResponse().getStatus();
                    }));
                }
                start.countDown();
                for (Future<Integer> result : results) {
                    assertThat(result.get()).isEqualTo(200);
                }
            }
            assertThat(userRepository.findByKeycloakId(subject)).isPresent();
        }
    }

    @Test
    void accountWithoutEmailCanBeProvisioned() throws Exception {
        String token = "Bearer " + TestJwtSupport.createToken("kc-no-email", null, "Sans Email", List.of("USER"));

        mockMvc.perform(get("/api/v1/users/me").header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").doesNotExist());
    }

    @Test
    void clientMistakesReturn4xxInsteadOf500() throws Exception {
        String user = token("kc-http-errors", "USER");
        String admin = token("kc-http-errors-admin", "ADMIN");

        mockMvc.perform(get("/api/v1/does-not-exist").header("Authorization", user))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error").value("NOT_FOUND"));
        mockMvc.perform(delete("/api/v1/users/me").header("Authorization", user))
                .andExpect(status().isMethodNotAllowed())
                .andExpect(jsonPath("$.error").value("METHOD_NOT_ALLOWED"));
        mockMvc.perform(put("/api/v1/users/me").header("Authorization", user)
                        .contentType(MediaType.TEXT_PLAIN).content("hello"))
                .andExpect(status().isUnsupportedMediaType());
        mockMvc.perform(get("/api/v1/admin/users?sort=unknownField").header("Authorization", admin))
                .andExpect(status().isBadRequest());
    }

    private static String token(String subject, String role) {
        return "Bearer " + TestJwtSupport.createToken(
                subject, subject + "@darbikhir.ma", "Test " + subject, List.of(role));
    }

    private void provision(String token) throws Exception {
        mockMvc.perform(get("/api/v1/users/me").header("Authorization", token)).andExpect(status().isOk());
    }

    private User setStatus(String subject, UserStatus status) {
        User user = userRepository.findByKeycloakId(subject).orElseThrow();
        user.setStatus(status);
        return userRepository.save(user);
    }

    private org.springframework.test.web.servlet.ResultActions changeStatus(
            String adminToken, User target, String status) throws Exception {
        return mockMvc.perform(patch("/api/v1/admin/users/{id}/status", target.getId())
                .header("Authorization", adminToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"status\":\"" + status + "\"}"));
    }
}
