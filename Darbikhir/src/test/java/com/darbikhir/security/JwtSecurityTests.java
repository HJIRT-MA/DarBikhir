package com.darbikhir.security;

import com.darbikhir.support.TestJwtSupport;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;

import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(TestJwtSupport.class)
@ExtendWith(OutputCaptureExtension.class)
class JwtSecurityTests {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void missingTokenOnProtectedEndpointReturns401() throws Exception {
        mockMvc.perform(get("/api/v1/users/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("UNAUTHORIZED"));
    }

    @Test
    void malformedTokenReturns401() throws Exception {
        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer not-a-valid-jwt"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("UNAUTHORIZED"));
    }

    @Test
    void expiredTokenReturns401() throws Exception {
        String token = TestJwtSupport.createExpiredToken("kc-expired-1", List.of("USER"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void notYetValidTokenReturns401() throws Exception {
        String token = TestJwtSupport.createNotYetValidToken("kc-nbf-1", List.of("USER"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void wrongSignatureTokenReturns401() throws Exception {
        String token = TestJwtSupport.createWrongSignatureToken("kc-forged-1", List.of("ADMIN"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void wrongAudienceTokenReturns401() throws Exception {
        String token = TestJwtSupport.createWrongAudienceToken("kc-aud-1", List.of("USER"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void wrongIssuerTokenReturns401() throws Exception {
        String token = TestJwtSupport.createWrongIssuerToken("kc-iss-1", List.of("USER"));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    @ParameterizedTest
    @ValueSource(strings = {"USER", "OWNER", "SEMSAR"})
    void nonAdminRolesOnAdminEndpointReturn403(String role) throws Exception {
        String token = TestJwtSupport.createToken(
                "kc-nonadmin-" + role, role.toLowerCase() + "@darbikhir.ma", role + " User", List.of(role));

        mockMvc.perform(get("/api/v1/admin/users")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error").value("FORBIDDEN"));
    }

    @ParameterizedTest
    @ValueSource(strings = {"USER", "OWNER", "SEMSAR", "ADMIN"})
    void allSupportedRolesAuthenticateAndMapOnMeEndpoint(String role) throws Exception {
        String token = TestJwtSupport.createToken(
                "kc-role-" + role, role.toLowerCase() + "-me@darbikhir.ma", role + " Member", List.of(role));

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.roles", hasSize(1)))
                .andExpect(jsonPath("$.roles[0]").value(role));
    }

    @Test
    void unknownRolesAreFilteredAndResourceAccessRolesAreMapped() throws Exception {
        String token = TestJwtSupport.createTokenWithClientRoles(
                "kc-client-roles-1",
                "semsar@darbikhir.ma",
                "Semsar Pro",
                List.of("USER", "UNTRUSTED_SUPERUSER"),
                List.of("SEMSAR", "OWNER")
        );

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.roles", hasSize(3)))
                .andExpect(jsonPath("$.roles", containsInAnyOrder("USER", "OWNER", "SEMSAR")));
    }

    @Test
    void validAuthorizedAdminTokenSucceeds() throws Exception {
        String token = TestJwtSupport.createToken("kc-admin-1", "admin@darbikhir.ma", "Platform Admin", List.of("ADMIN"));

        mockMvc.perform(get("/api/v1/admin/users")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isArray());
    }

    @Test
    void publicActuatorHealthAndSwaggerDocsAreAccessible() throws Exception {
        mockMvc.perform(get("/actuator/health"))
                .andExpect(status().isOk());
        mockMvc.perform(get("/v3/api-docs"))
                .andExpect(status().isOk());
    }

    @Test
    void auditLogsRecordDeniedRequestsWithoutLeakingTokens(CapturedOutput output) throws Exception {
        String token = TestJwtSupport.createToken("kc-audit-user", "audit@darbikhir.ma", "Audit User", List.of("USER"));

        mockMvc.perform(get("/api/v1/users/me"))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/v1/admin/users")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isForbidden());

        String logs = output.getOut();
        org.assertj.core.api.Assertions.assertThat(logs)
                .contains("SECURITY_AUDIT event=UNAUTHORIZED method=GET path=/api/v1/users/me")
                .contains("SECURITY_AUDIT event=FORBIDDEN")
                .doesNotContain(token);
    }
}
