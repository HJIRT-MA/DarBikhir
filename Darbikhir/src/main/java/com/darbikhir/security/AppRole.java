package com.darbikhir.security;

import java.util.Arrays;
import java.util.Optional;

public enum AppRole {
    USER,
    OWNER,
    SEMSAR,
    ADMIN;

    public static Optional<AppRole> fromTokenRole(String roleName) {
        if (roleName == null || roleName.isBlank()) {
            return Optional.empty();
        }
        String normalized = roleName.trim().toUpperCase();
        if (normalized.startsWith("ROLE_")) {
            normalized = normalized.substring(5);
        }
        String candidate = normalized;
        return Arrays.stream(values())
                .filter(role -> role.name().equals(candidate))
                .findFirst();
    }

    public String asAuthority() {
        return "ROLE_" + name();
    }
}
