package com.darbikhir.security;

import org.springframework.core.convert.converter.Converter;
import org.springframework.security.authentication.AbstractAuthenticationToken;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;

/**
 * Maps Keycloak realm_access.roles and resource_access[client].roles into Spring Security ROLE_* authorities.
 * Only whitelisted {@link AppRole} values are accepted; arbitrary claims cannot grant privileges.
 * Roles granted by DarBikhir itself (for example OWNER) are added from the database, except ADMIN.
 */
public class KeycloakJwtAuthenticationConverter implements Converter<Jwt, AbstractAuthenticationToken> {

    private final String resourceClientId;
    private final Function<String, List<AppRole>> grantedRolesBySubject;

    public KeycloakJwtAuthenticationConverter(
            String resourceClientId, Function<String, List<AppRole>> grantedRolesBySubject) {
        this.resourceClientId = resourceClientId;
        this.grantedRolesBySubject = grantedRolesBySubject;
    }

    @Override
    public AbstractAuthenticationToken convert(Jwt jwt) {
        Set<GrantedAuthority> authorities = new LinkedHashSet<>();

        extractRoles(jwt.getClaim("realm_access"), authorities);

        Object resourceAccessObj = jwt.getClaim("resource_access");
        if (resourceAccessObj instanceof Map<?, ?> resourceAccess && resourceClientId != null) {
            extractRoles(resourceAccess.get(resourceClientId), authorities);
        }

        grantedRolesBySubject.apply(jwt.getSubject()).stream()
                .filter(role -> role != AppRole.ADMIN)
                .forEach(role -> authorities.add(new SimpleGrantedAuthority(role.asAuthority())));

        return new JwtAuthenticationToken(jwt, authorities, jwt.getSubject());
    }

    private void extractRoles(Object accessSection, Set<GrantedAuthority> target) {
        if (!(accessSection instanceof Map<?, ?> accessMap)) {
            return;
        }
        Object rolesObj = accessMap.get("roles");
        if (!(rolesObj instanceof Collection<?> roles)) {
            return;
        }
        for (Object roleObj : roles) {
            if (roleObj instanceof String roleName) {
                AppRole.fromTokenRole(roleName)
                        .ifPresent(appRole -> target.add(new SimpleGrantedAuthority(appRole.asAuthority())));
            }
        }
    }
}
