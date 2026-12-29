package com.darbikhir.security;

import com.darbikhir.config.AppProperties;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.RSASSASigner;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;

import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.time.Duration;
import java.time.Instant;
import java.util.Date;
import java.util.concurrent.atomic.AtomicInteger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** A small server plays the part of Keycloak, so it can really be stopped and started again. */
@ExtendWith(OutputCaptureExtension.class)
class KeycloakKeySourceTests {

    private static final Duration CACHE = Duration.ofSeconds(2);

    private final AtomicInteger requests = new AtomicInteger();
    private RSAKey key;
    private HttpServer keycloak;
    private int port;

    @BeforeEach
    void startKeycloak() throws Exception {
        key = new RSAKeyGenerator(2048).keyID("current").generate();
        start(0);
    }

    @AfterEach
    void stopKeycloak() {
        keycloak.stop(0);
    }

    @Test
    void keysAreAskedOnceForManyTokens() throws Exception {
        JwtDecoder decoder = decoder(Duration.ofMinutes(5), Duration.ofHours(1));

        for (int i = 0; i < 20; i++) {
            decoder.decode(token(key, Duration.ofMinutes(5)));
        }

        assertThat(requests).hasValue(1);
    }

    @Test
    void validTokenStillWorksWhenKeycloakStopsAfterTheCacheExpired(CapturedOutput output) throws Exception {
        JwtDecoder decoder = decoder(CACHE, Duration.ofHours(1));
        String token = token(key, Duration.ofMinutes(5));
        decoder.decode(token);

        keycloak.stop(0);
        waitForExpiredCache();

        assertThat(decoder.decode(token).getSubject()).isEqualTo("member");
        assertThat(output).contains("Keycloak does not answer").contains("Cause: ");
    }

    @Test
    void anOutageNeverSkipsTheChecks() throws Exception {
        JwtDecoder decoder = decoder(CACHE, Duration.ofHours(1));
        decoder.decode(token(key, Duration.ofMinutes(5)));
        keycloak.stop(0);
        waitForExpiredCache();

        RSAKey forged = new RSAKeyGenerator(2048).keyID("current").generate();
        String forgedToken = token(forged, Duration.ofMinutes(5));
        String expiredToken = token(key, Duration.ofMinutes(-5));

        assertThatThrownBy(() -> decoder.decode(forgedToken)).isInstanceOf(BadJwtException.class);
        assertThatThrownBy(() -> decoder.decode(expiredToken)).isInstanceOf(BadJwtException.class);
    }

    @Test
    void theLastKnownKeysAreNotKeptForever() throws Exception {
        JwtDecoder decoder = decoder(CACHE, Duration.ofMillis(400));
        String token = token(key, Duration.ofMinutes(5));
        decoder.decode(token);

        keycloak.stop(0);
        waitForExpiredCache();

        assertThatThrownBy(() -> decoder.decode(token))
                .isInstanceOf(JwtException.class)
                .isNotInstanceOf(BadJwtException.class);
    }

    @Test
    void withoutAnyKeyTheTokenIsRefusedThenWorksWhenKeycloakReturns() throws Exception {
        keycloak.stop(0);
        JwtDecoder decoder = decoder(CACHE, Duration.ofHours(1));
        String token = token(key, Duration.ofMinutes(5));

        assertThatThrownBy(() -> decoder.decode(token))
                .isInstanceOf(JwtException.class)
                .isNotInstanceOf(BadJwtException.class);

        start(port);
        waitForExpiredCache();

        assertThat(decoder.decode(token).getSubject()).isEqualTo("member");
    }

    @Test
    void aNewKeyOfKeycloakIsFoundWithoutARestart() throws Exception {
        JwtDecoder decoder = decoder(CACHE, Duration.ofHours(1));
        decoder.decode(token(key, Duration.ofMinutes(5)));

        key = new RSAKeyGenerator(2048).keyID("next").generate();
        waitForExpiredCache();

        assertThat(decoder.decode(token(key, Duration.ofMinutes(5))).getSubject()).isEqualTo("member");
    }

    private static void waitForExpiredCache() throws InterruptedException {
        Thread.sleep(CACHE.toMillis() + 200);
    }

    private void start(int wantedPort) throws IOException {
        keycloak = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), wantedPort), 0);
        port = keycloak.getAddress().getPort();
        keycloak.createContext("/certs", exchange -> {
            requests.incrementAndGet();
            byte[] body = new JWKSet(key.toPublicJWK()).toString().getBytes();
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        keycloak.start();
    }

    private JwtDecoder decoder(Duration cache, Duration outageTolerance) {
        AppProperties.Keys keys = new AppProperties.Keys();
        keys.setCache(cache);
        keys.setOutageTolerance(outageTolerance);
        keys.setTimeout(Duration.ofMillis(100));
        String address = "http://" + InetAddress.getLoopbackAddress().getHostAddress() + ":" + port + "/certs";
        return NimbusJwtDecoder.withJwkSource(KeycloakKeySource.create(address, keys)).build();
    }

    private static String token(RSAKey signingKey, Duration validity) throws Exception {
        Instant expiry = Instant.now().plus(validity);
        SignedJWT jwt = new SignedJWT(
                new JWSHeader.Builder(JWSAlgorithm.RS256).keyID(signingKey.getKeyID()).build(),
                new JWTClaimsSet.Builder()
                        .subject("member")
                        .issueTime(Date.from(expiry.minus(Duration.ofMinutes(15))))
                        .expirationTime(Date.from(expiry))
                        .build());
        jwt.sign(new RSASSASigner(signingKey));
        return jwt.serialize();
    }
}
