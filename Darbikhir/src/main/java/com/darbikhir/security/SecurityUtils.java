package com.darbikhir.security;

import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;

import java.util.List;

public final class SecurityUtils {

    private SecurityUtils() {
    }

    public static List<String> extractRoleNames(Authentication authentication) {
        if (authentication == null) {
            return List.of();
        }
        return authentication.getAuthorities().stream()
                .map(GrantedAuthority::getAuthority)
                .filter(auth -> auth != null && auth.startsWith("ROLE_"))
                .map(auth -> auth.substring(5))
                .sorted()
                .toList();
    }

    public static boolean hasRole(Authentication authentication, AppRole role) {
        if (authentication == null) {
            return false;
        }
        String target = role.asAuthority();
        return authentication.getAuthorities().stream()
                .anyMatch(a -> target.equals(a.getAuthority()));
    }

    public static String extractSubject(Jwt jwt) {
        if (jwt == null || jwt.getSubject() == null || jwt.getSubject().isBlank()) {
            throw new IllegalStateException("Authenticated JWT is missing subject (sub) claim");
        }
        return jwt.getSubject();
    }
}
