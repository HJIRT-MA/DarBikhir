package com.darbikhir.security;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.net.ConnectException;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@ExtendWith(OutputCaptureExtension.class)
class AuthServiceOutageTests {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @Test
    void keysOutOfReachRefusesTheRequestAndSaysWhy(CapturedOutput output) throws Exception {
        when(jwtDecoder.decode(anyString())).thenThrow(
                new JwtException("no keys", new ConnectException("Connection refused")));

        mockMvc.perform(get("/api/v1/users/me").header("Authorization", "Bearer secret-token"))
                .andExpect(status().isServiceUnavailable())
                .andExpect(header().exists("Retry-After"))
                .andExpect(jsonPath("$.error").value("AUTH_SERVICE_UNAVAILABLE"));

        assertThat(output)
                .contains("event=AUTH_SERVICE_UNAVAILABLE")
                .contains("ConnectException: Connection refused")
                .doesNotContain("secret-token");
    }

    @Test
    void refusedTokenIsStill401() throws Exception {
        when(jwtDecoder.decode(anyString())).thenThrow(new BadJwtException("bad signature"));

        mockMvc.perform(get("/api/v1/users/me").header("Authorization", "Bearer secret-token"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("UNAUTHORIZED"));
    }

    @Test
    void visitorsAreNotConcernedByTheOutage() throws Exception {
        mockMvc.perform(get("/api/v1/listings")).andExpect(status().isOk());
    }
}
