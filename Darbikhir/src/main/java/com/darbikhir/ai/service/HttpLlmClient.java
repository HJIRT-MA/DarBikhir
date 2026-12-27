package com.darbikhir.ai.service;

import com.darbikhir.config.AppProperties;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import java.util.Map;

/**
 * Calls an OpenAI-compatible Chat Completions endpoint with strict timeouts.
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
        String payload = objectMapper.writeValueAsString(Map.of(
                "model", model,
                "temperature", 0,
                "messages", List.of(
                        Map.of("role", "system", "content", systemPrompt),
                        Map.of("role", "user", "content", "<user_query>\n" + userQuery + "\n</user_query>")
                )
        ));
        HttpRequest request = HttpRequest.newBuilder(URI.create(endpoint))
                .timeout(timeout)
                .header("Content-Type", "application/json")
                .header("Authorization", "Bearer " + apiKey)
                .POST(HttpRequest.BodyPublishers.ofString(payload))
                .build();
        try {
            HttpResponse<String> response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                throw new IllegalStateException("LLM endpoint returned status " + response.statusCode());
            }
            JsonNode root = objectMapper.readTree(response.body());
            JsonNode content = root.path("choices").path(0).path("message").path("content");
            if (!content.isString() || content.asString().isBlank()) {
                throw new IllegalStateException("LLM response contained no text content");
            }
            return content.asString();
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("LLM request interrupted", ex);
        } catch (IOException ex) {
            throw new IllegalStateException("LLM request failed", ex);
        }
    }
}
