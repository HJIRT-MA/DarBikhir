package com.darbikhir.security;

import com.darbikhir.config.AppProperties;
import com.nimbusds.jose.jwk.source.JWKSource;
import com.nimbusds.jose.jwk.source.JWKSourceBuilder;
import com.nimbusds.jose.jwk.source.OutageTolerantJWKSetSource.OutageEvent;
import com.nimbusds.jose.jwk.source.RetryingJWKSetSource.RetrialEvent;
import com.nimbusds.jose.proc.SecurityContext;
import com.nimbusds.jose.util.DefaultResourceRetriever;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.net.MalformedURLException;
import java.net.URI;
import java.time.Duration;

/**
 * Public keys of Keycloak, used to check the signature of each token.
 * They are kept in memory and refreshed in the background. If Keycloak stops answering, the last known
 * keys stay usable for a limited time: a valid token still works, and every token is still fully checked.
 */
final class KeycloakKeySource {

    private static final Logger log = LoggerFactory.getLogger(KeycloakKeySource.class);

    private KeycloakKeySource() {
    }

    static JWKSource<SecurityContext> create(String jwkSetUri, AppProperties.Keys keys) {
        int timeout = Math.toIntExact(keys.getTimeout().toMillis());
        long cache = keys.getCache().toMillis();
        // One attempt, and one retry after a network error.
        long refreshTimeout = 4L * timeout + 1_000;
        try {
            return JWKSourceBuilder
                    .<SecurityContext>create(
                            URI.create(jwkSetUri).toURL(),
                            new DefaultResourceRetriever(timeout, timeout, JWKSourceBuilder.DEFAULT_HTTP_SIZE_LIMIT))
                    .cache(cache, refreshTimeout)
                    .refreshAheadCache(Math.min(Duration.ofSeconds(30).toMillis(), cache / 4), false)
                    // A token signed with an unknown key asks for a refresh: this protects Keycloak.
                    .rateLimited(Math.min(Duration.ofSeconds(10).toMillis(), cache / 2))
                    .retrying(event -> {
                        if (event instanceof RetrialEvent<?> retrial) {
                            log.warn("Keycloak keys: first attempt failed, trying again. Cause: {}",
                                    cause(retrial.getException()));
                        }
                    })
                    .outageTolerant(keys.getOutageTolerance().toMillis(), event -> {
                        if (event instanceof OutageEvent<?> outage) {
                            log.warn("Keycloak does not answer: its last known keys are used for {} s more. Cause: {}",
                                    outage.getRemainingTime() / 1_000, cause(outage.getException()));
                        }
                    })
                    .build();
        } catch (IllegalArgumentException | MalformedURLException e) {
            throw new IllegalStateException("Invalid settings for the Keycloak keys (" + jwkSetUri + "): " + e.getMessage(), e);
        }
    }

    /** The deepest cause names the real problem, such as a refused connection. */
    static String cause(Throwable error) {
        Throwable root = error;
        while (root.getCause() != null && root.getCause() != root) {
            root = root.getCause();
        }
        return root.getClass().getSimpleName() + ": " + root.getMessage();
    }
}
