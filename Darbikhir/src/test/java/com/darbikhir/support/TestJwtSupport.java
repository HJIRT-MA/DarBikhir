package com.darbikhir.support;

import com.darbikhir.config.AppProperties;
import com.darbikhir.security.AudienceValidator;
import com.nimbusds.jose.JOSEException;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.RSASSASigner;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;

import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.Map;

/**
 * Generates real RSA-signed JWTs mimicking Keycloak access tokens and provides a real
 * NimbusJwtDecoder enforcing signature, issuer, expiration, not-before, and audience.
 */
@TestConfiguration
public class TestJwtSupport {

    public static final String TEST_ISSUER = "http://localhost:8080/realms/darbikhir";
    public static final String TEST_AUDIENCE = "darbikhir-api";

    private static final RSAKey RSA_KEY = generateKey();
    private static final RSAKey OTHER_KEY = generateKey();

    private static RSAKey generateKey() {
        try {
            return new RSAKeyGenerator(2048).keyID("test-key").generate();
        } catch (JOSEException e) {
            throw new IllegalStateException("Failed to generate RSA test key", e);
        }
    }

    @Bean
    @Primary
    public JwtDecoder testJwtDecoder(AppProperties appProperties) throws JOSEException {
        NimbusJwtDecoder decoder = NimbusJwtDecoder.withPublicKey(RSA_KEY.toRSAPublicKey()).build();
        OAuth2TokenValidator<Jwt> validator = new DelegatingOAuth2TokenValidator<>(
                JwtValidators.createDefaultWithIssuer(TEST_ISSUER),
                new AudienceValidator(appProperties.getSecurity().getAudience())
        );
        decoder.setJwtValidator(validator);
        return decoder;
    }

    public static String createToken(String subject, String email, String name, List<String> roles) {
        return createToken(subject, email, name, roles, TEST_ISSUER, List.of(TEST_AUDIENCE),
                Instant.now().minusSeconds(5), Instant.now().plusSeconds(3600), RSA_KEY);
    }

    public static String createExpiredToken(String subject, List<String> roles) {
        return createToken(subject, "expired@darbikhir.ma", "Expired User", roles, TEST_ISSUER,
                List.of(TEST_AUDIENCE), Instant.now().minusSeconds(7200), Instant.now().minusSeconds(60), RSA_KEY);
    }

    public static String createNotYetValidToken(String subject, List<String> roles) {
        return createToken(subject, "future@darbikhir.ma", "Future User", roles, TEST_ISSUER,
                List.of(TEST_AUDIENCE), Instant.now().plusSeconds(600), Instant.now().plusSeconds(3600), RSA_KEY);
    }

    public static String createTokenWithClientRoles(
            String subject, String email, String name, List<String> realmRoles, List<String> clientRoles) {
        try {
            JWTClaimsSet claims = new JWTClaimsSet.Builder()
                    .subject(subject)
                    .issuer(TEST_ISSUER)
                    .audience(List.of(TEST_AUDIENCE))
                    .issueTime(Date.from(Instant.now()))
                    .notBeforeTime(Date.from(Instant.now().minusSeconds(5)))
                    .expirationTime(Date.from(Instant.now().plusSeconds(3600)))
                    .claim("email", email)
                    .claim("name", name)
                    .claim("preferred_username", email)
                    .claim("realm_access", Map.of("roles", realmRoles))
                    .claim("resource_access", Map.of(TEST_AUDIENCE, Map.of("roles", clientRoles)))
                    .build();

            SignedJWT signedJWT = new SignedJWT(
                    new JWSHeader.Builder(JWSAlgorithm.RS256).keyID(RSA_KEY.getKeyID()).build(),
                    claims
            );
            signedJWT.sign(new RSASSASigner(RSA_KEY));
            return signedJWT.serialize();
        } catch (JOSEException e) {
            throw new IllegalStateException("Failed to sign test JWT", e);
        }
    }

    public static String createWrongAudienceToken(String subject, List<String> roles) {
        return createToken(subject, "wrong-aud@darbikhir.ma", "Wrong Aud", roles, TEST_ISSUER,
                List.of("some-other-client"), Instant.now().minusSeconds(5), Instant.now().plusSeconds(3600), RSA_KEY);
    }

    public static String createWrongSignatureToken(String subject, List<String> roles) {
        return createToken(subject, "forged@darbikhir.ma", "Forged User", roles, TEST_ISSUER,
                List.of(TEST_AUDIENCE), Instant.now().minusSeconds(5), Instant.now().plusSeconds(3600), OTHER_KEY);
    }

    public static String createWrongIssuerToken(String subject, List<String> roles) {
        return createToken(subject, "wrong-iss@darbikhir.ma", "Wrong Iss", roles, "https://evil.example/realms/fake",
                List.of(TEST_AUDIENCE), Instant.now().minusSeconds(5), Instant.now().plusSeconds(3600), RSA_KEY);
    }

    private static String createToken(
            String subject,
            String email,
            String name,
            List<String> roles,
            String issuer,
            List<String> audience,
            Instant notBefore,
            Instant expiresAt,
            RSAKey signingKey) {
        try {
            JWTClaimsSet claims = new JWTClaimsSet.Builder()
                    .subject(subject)
                    .issuer(issuer)
                    .audience(audience)
                    .issueTime(Date.from(Instant.now()))
                    .notBeforeTime(Date.from(notBefore))
                    .expirationTime(Date.from(expiresAt))
                    .claim("email", email)
                    .claim("name", name)
                    .claim("preferred_username", email)
                    .claim("realm_access", Map.of("roles", roles))
                    .build();

            SignedJWT signedJWT = new SignedJWT(
                    new JWSHeader.Builder(JWSAlgorithm.RS256).keyID(signingKey.getKeyID()).build(),
                    claims
            );
            signedJWT.sign(new RSASSASigner(signingKey));
            return signedJWT.serialize();
        } catch (JOSEException e) {
            throw new IllegalStateException("Failed to sign test JWT", e);
        }
    }
}
