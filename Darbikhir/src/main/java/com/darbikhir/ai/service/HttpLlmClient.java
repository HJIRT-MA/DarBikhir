package com.darbikhir.ai.service;

import com.darbikhir.config.AppProperties;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

/**
 * Calls an OpenAI-compatible Chat Completions endpoint with an overall request+body deadline.
 * Never logs the user's query or API key.
 */
@Component
public class HttpLlmClient implements LlmClient {

    private final ObjectMapper objectMapper;
    private final HttpClient httpClient;

    public HttpLlmClient(ObjectMapper objectMapper, AppProperties properties) {
        this.objectMapper = objectMapper;
        Duration timeout = properties.getAi().getTimeout();
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(timeout == null ? Duration.ofSeconds(4) : timeout)
                .build();
    }

    @Override
    public String extractFiltersJson(
            String endpoint,
            String apiKey,
            String model,
            String systemPrompt,
            String userQuery,
            Duration timeout) {
        long deadlineMs = Math.max(50L, (timeout == null ? Duration.ofSeconds(4) : timeout).toMillis());
        String payload = objectMapper.writeValueAsString(Map.of(
                "model", model,
                "temperature", 0,
                "messages", List.of(
                        Map.of("role", "system", "content", systemPrompt),
                        Map.of("role", "user", "content", "<user_query>\n" + userQuery + "\n</user_query>")
                )
        ));
        HttpRequest request = HttpRequest.newBuilder(URI.create(endpoint))
                .timeout(Duration.ofMillis(deadlineMs))
                .header("Content-Type", "application/json")
                .header("Authorization", "Bearer " + apiKey)
                .POST(HttpRequest.BodyPublishers.ofString(payload))
                .build();
        CompletableFuture<HttpResponse<String>> future =
                httpClient.sendAsync(request, HttpResponse.BodyHandlers.ofString());
        try {
            HttpResponse<String> response = future.get(deadlineMs, TimeUnit.MILLISECONDS);
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                throw new IllegalStateException("LLM endpoint returned status " + response.statusCode());
            }
            JsonNode root = objectMapper.readTree(response.body());
            JsonNode content = root.path("choices").path(0).path("message").path("content");
            if (!content.isString() || content.asString().isBlank()) {
                throw new IllegalStateException("LLM response contained no text content");
            }
            return content.asString();
        } catch (TimeoutException ex) {
            future.cancel(true);
            throw new IllegalStateException("LLM request timed out", ex);
        } catch (InterruptedException ex) {
            future.cancel(true);
            Thread.currentThread().interrupt();
            throw new IllegalStateException("LLM request interrupted", ex);
        } catch (ExecutionException ex) {
            throw new IllegalStateException("LLM request failed", ex.getCause());
        }
    }
}
