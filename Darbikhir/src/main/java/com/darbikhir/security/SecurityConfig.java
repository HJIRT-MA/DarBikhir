package com.darbikhir.security;

import com.darbikhir.config.AppProperties;
import com.darbikhir.user.repository.UserRepository;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.boot.security.oauth2.server.resource.autoconfigure.OAuth2ResourceServerProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.authorization.AuthorityAuthorizationManager;
import org.springframework.security.authorization.AuthorizationManager;
import org.springframework.security.authorization.AuthorizationManagers;
import org.springframework.security.config.ObjectPostProcessor;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtTimestampValidator;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.server.resource.web.authentication.BearerTokenAuthenticationFilter;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.access.intercept.RequestAuthorizationContext;
import org.springframework.util.StringUtils;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.ArrayList;
import java.util.List;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    private final AppProperties appProperties;
    private final RestAuthenticationEntryPoint authenticationEntryPoint;
    private final RestAccessDeniedHandler accessDeniedHandler;
    private final BearerFailureHandler bearerFailureHandler;
    private final ActiveAccountAuthorizationManager activeAccount;
    private final UserRepository userRepository;

    public SecurityConfig(
            AppProperties appProperties,
            RestAuthenticationEntryPoint authenticationEntryPoint,
            RestAccessDeniedHandler accessDeniedHandler,
            BearerFailureHandler bearerFailureHandler,
            ActiveAccountAuthorizationManager activeAccount,
            UserRepository userRepository) {
        this.appProperties = appProperties;
        this.authenticationEntryPoint = authenticationEntryPoint;
        this.accessDeniedHandler = accessDeniedHandler;
        this.bearerFailureHandler = bearerFailureHandler;
        this.activeAccount = activeAccount;
        this.userRepository = userRepository;
    }

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        KeycloakJwtAuthenticationConverter jwtConverter =
                new KeycloakJwtAuthenticationConverter(
                        appProperties.getSecurity().getResourceClientId(),
                        userRepository::findGrantedRolesByKeycloakId);
        AuthorizationManager<RequestAuthorizationContext> activeAdmin =
                AuthorizationManagers.allOf(AuthorityAuthorizationManager.hasRole("ADMIN"), activeAccount);

        http
                .csrf(AbstractHttpConfigurer::disable)
                .cors(cors -> cors.configurationSource(corsConfigurationSource()))
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .exceptionHandling(exceptions -> exceptions
                        .authenticationEntryPoint(authenticationEntryPoint)
                        .accessDeniedHandler(accessDeniedHandler))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers(
                                "/swagger-ui.html",
                                "/swagger-ui/**",
                                "/v3/api-docs/**",
                                "/actuator/health",
                                "/actuator/health/**",
                                "/actuator/info"
                        ).permitAll()
                        .requestMatchers("/actuator/**").access(activeAdmin)
                        .requestMatchers("/api/v1/admin/**").access(activeAdmin)
                        .requestMatchers(HttpMethod.GET, "/api/v1/users/*/public-profile").permitAll()
                        // Personal pages live under public paths, so they must be matched first.
                        .requestMatchers(
                                "/api/v1/listings/mine",
                                "/api/v1/listings/favorites",
                                "/api/v1/semsars/me",
                                "/api/v1/communities/joined",
                                "/api/v1/posts/home",
                                "/api/v1/posts/saved",
                                "/api/v1/members/blocked"
                        ).access(activeAccount)
                        .requestMatchers(
                                HttpMethod.GET,
                                "/api/v1/listings",
                                "/api/v1/listings/*",
                                "/api/v1/listings/explore/zones",
                                "/api/v1/listings/*/images/*",
                                "/api/v1/communities",
                                "/api/v1/communities/*",
                                "/api/v1/communities/*/posts",
                                "/api/v1/communities/*/moderators",
                                "/api/v1/posts",
                                "/api/v1/posts/*",
                                "/api/v1/posts/*/comments",
                                "/api/v1/posts/*/images/*",
                                "/api/v1/members/*",
                                "/api/v1/members/*/posts",
                                "/api/v1/members/*/comments",
                                "/api/v1/semsars/*"
                        ).permitAll()
                        // Suspended users may still read their own profile, so the app can show their status.
                        .requestMatchers(HttpMethod.GET, "/api/v1/users/me").authenticated()
                        .anyRequest().access(activeAccount))
                .oauth2ResourceServer(oauth2 -> oauth2
                        .withObjectPostProcessor(new ObjectPostProcessor<BearerTokenAuthenticationFilter>() {
                            @Override
                            public <O extends BearerTokenAuthenticationFilter> O postProcess(O filter) {
                                filter.setAuthenticationFailureHandler(bearerFailureHandler);
                                return filter;
                            }
                        })
                        .authenticationEntryPoint(authenticationEntryPoint)
                        .accessDeniedHandler(accessDeniedHandler)
                        .jwt(jwt -> jwt.jwtAuthenticationConverter(jwtConverter)));

        return http.build();
    }

    /**
     * Configures JWT signature, issuer, timestamp (exp/nbf), and audience validation.
     * Supports separate jwk-set-uri and issuer-uri so Docker networking remains consistent
     * with the external token issuer claim without weakening validation.
     */
    @Bean
    @ConditionalOnMissingBean(JwtDecoder.class)
    public JwtDecoder jwtDecoder(OAuth2ResourceServerProperties properties) {
        OAuth2ResourceServerProperties.Jwt jwtProps = properties.getJwt();
        String jwkSetUri = jwtProps.getJwkSetUri();
        String issuerUri = jwtProps.getIssuerUri();

        if (!StringUtils.hasText(jwkSetUri) && StringUtils.hasText(issuerUri)) {
            jwkSetUri = issuerUri.endsWith("/")
                    ? issuerUri + "protocol/openid-connect/certs"
                    : issuerUri + "/protocol/openid-connect/certs";
        }
        if (!StringUtils.hasText(jwkSetUri)) {
            throw new IllegalStateException(
                    "Either spring.security.oauth2.resourceserver.jwt.jwk-set-uri or issuer-uri must be configured");
        }

        NimbusJwtDecoder decoder = NimbusJwtDecoder
                .withJwkSource(KeycloakKeySource.create(jwkSetUri, appProperties.getSecurity().getKeys()))
                .build();
        List<OAuth2TokenValidator<Jwt>> validators = new ArrayList<>();
        if (StringUtils.hasText(issuerUri)) {
            validators.add(JwtValidators.createDefaultWithIssuer(issuerUri));
        } else {
            validators.add(new JwtTimestampValidator());
        }
        if (appProperties.getSecurity().isEnforceAudience()) {
            validators.add(new AudienceValidator(appProperties.getSecurity().getAudience()));
        }
        decoder.setJwtValidator(new DelegatingOAuth2TokenValidator<>(validators));
        return decoder;
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration config = new CorsConfiguration();
        config.setAllowedOriginPatterns(appProperties.getCors().getAllowedOrigins());
        config.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        config.setAllowedHeaders(List.of("Authorization", "Content-Type", "Accept"));
        config.setExposedHeaders(List.of("Location"));
        config.setAllowCredentials(false);
        config.setMaxAge(3600L);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/api/**", config);
        return source;
    }
}
