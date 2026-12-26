package com.darbikhir.security;

import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.repository.UserRepository;
import org.springframework.security.authorization.AuthorizationDecision;
import org.springframework.security.authorization.AuthorizationManager;
import org.springframework.security.authorization.AuthorizationResult;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.security.web.access.intercept.RequestAuthorizationContext;
import org.springframework.stereotype.Component;

import java.util.function.Supplier;

/**
 * Requires an authenticated user whose DarBikhir account is not suspended.
 * The status is read from the database on every request, so a suspension applies immediately,
 * without waiting for the access token to expire.
 */
@Component
public class ActiveAccountAuthorizationManager implements AuthorizationManager<RequestAuthorizationContext> {

    private final UserRepository userRepository;

    public ActiveAccountAuthorizationManager(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    @Override
    public AuthorizationResult authorize(
            Supplier<? extends Authentication> authentication, RequestAuthorizationContext context) {
        if (!(authentication.get() instanceof JwtAuthenticationToken token) || !token.isAuthenticated()) {
            return new AuthorizationDecision(false);
        }
        // A user without a DarBikhir profile yet has never been suspended.
        boolean suspended = userRepository.findStatusByKeycloakId(token.getName())
                .filter(status -> status == UserStatus.SUSPENDED)
                .isPresent();
        if (suspended) {
            throw new AccountSuspendedException();
        }
        return new AuthorizationDecision(true);
    }
}
