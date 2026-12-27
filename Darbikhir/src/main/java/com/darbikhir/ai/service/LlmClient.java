package com.darbikhir.ai.service;

import java.time.Duration;

/** Abstraction over the external language model transport, so timeouts and failures can be tested offline. */
public interface LlmClient {

    /** Sends the system prompt and untrusted user query; returns raw model text content. */
    String extractFiltersJson(
            String endpoint,
            String apiKey,
            String model,
            String systemPrompt,
            String userQuery,
            Duration timeout);
}
