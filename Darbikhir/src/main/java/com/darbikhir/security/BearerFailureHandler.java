package com.darbikhir.security;

import com.darbikhir.common.response.ApiErrorResponse;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.AuthenticationServiceException;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.web.authentication.AuthenticationFailureHandler;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.util.List;

/**
 * Separates a refused token ({@code 401}) from a token that cannot be checked because the keys of Keycloak
 * are out of reach ({@code 503}). In both cases the request is refused.
 */
@Component
public class BearerFailureHandler implements AuthenticationFailureHandler {

    private static final Logger log = LoggerFactory.getLogger(BearerFailureHandler.class);

    private final RestAuthenticationEntryPoint entryPoint;
    private final ObjectMapper objectMapper;

    public BearerFailureHandler(RestAuthenticationEntryPoint entryPoint, ObjectMapper objectMapper) {
        this.entryPoint = entryPoint;
        this.objectMapper = objectMapper;
    }

    @Override
    public void onAuthenticationFailure(
            HttpServletRequest request,
            HttpServletResponse response,
            AuthenticationException exception) throws IOException {
        if (!(exception instanceof AuthenticationServiceException)) {
            entryPoint.commence(request, response, exception);
            return;
        }
        log.error("SECURITY_AUDIT event=AUTH_SERVICE_UNAVAILABLE method={} path={} cause=\"{}\"",
                request.getMethod(), request.getRequestURI(), KeycloakKeySource.cause(exception));
        ApiErrorResponse body = ApiErrorResponse.of(
                HttpStatus.SERVICE_UNAVAILABLE.value(),
                "AUTH_SERVICE_UNAVAILABLE",
                "The sign-in service cannot be reached, so the token could not be checked",
                List.of(),
                request.getRequestURI()
        );
        response.setStatus(HttpStatus.SERVICE_UNAVAILABLE.value());
        response.setHeader(HttpHeaders.RETRY_AFTER, "10");
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        objectMapper.writeValue(response.getOutputStream(), body);
    }
}
