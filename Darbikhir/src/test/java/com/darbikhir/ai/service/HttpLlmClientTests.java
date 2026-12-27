package com.darbikhir.ai.service;

import com.darbikhir.config.AppProperties;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class HttpLlmClientTests {

    private final ObjectMapper objectMapper = new ObjectMapper();

    @Test
    void cancelsSlowResponseBodyAtTotalDeadline() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/chat", exchange -> {
            exchange.sendResponseHeaders(200, 0);
            try (OutputStream out = exchange.getResponseBody()) {
                out.write("{\"choices\":[".getBytes(StandardCharsets.UTF_8));
                out.flush();
                Thread.sleep(1500);
            } catch (InterruptedException | IOException ignored) {
                // Client is expected to close on deadline.
            }
        });
        server.start();
        try {
            HttpLlmClient client = new HttpLlmClient(objectMapper, new AppProperties());
            String endpoint = "http://127.0.0.1:" + server.getAddress().getPort() + "/chat";

            long startNanos = System.nanoTime();
            assertThatThrownBy(() -> client.extractFiltersJson(
                    endpoint, "test-key", "test-model", "system", "Studio Rabat", Duration.ofMillis(200)))
                    .isInstanceOf(IllegalStateException.class)
                    .hasMessageContaining("timed out");
            long elapsedMs = Duration.ofNanos(System.nanoTime() - startNanos).toMillis();

            assertThat(elapsedMs).isLessThan(1000L);
        } finally {
            server.stop(0);
        }
    }

    @Test
    void extractsContentFromSuccessfulResponse() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/chat", exchange -> {
            byte[] body = "{\"choices\":[{\"message\":{\"content\":\"{\\\"city\\\":\\\"Rabat\\\"}\"}}]}"
                    .getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, body.length);
            try (OutputStream out = exchange.getResponseBody()) {
                out.write(body);
            }
        });
        server.start();
        try {
            HttpLlmClient client = new HttpLlmClient(objectMapper, new AppProperties());
            String endpoint = "http://127.0.0.1:" + server.getAddress().getPort() + "/chat";

            String content = client.extractFiltersJson(
                    endpoint, "test-key", "test-model", "system", "Studio Rabat", Duration.ofSeconds(2));

            assertThat(content).isEqualTo("{\"city\":\"Rabat\"}");
        } finally {
            server.stop(0);
        }
    }
}
