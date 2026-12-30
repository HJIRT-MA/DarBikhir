package com.darbikhir.chat.model;

import com.darbikhir.config.AppProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.function.Consumer;

/**
 * Runs an open model on our own machine with Ollama, so no message leaves it.
 * The native API is used because the OpenAI-compatible one cannot set the size of the context.
 */
@Component
public class OllamaChatModel implements ChatModel {

    private static final Duration CONNECT_TIMEOUT = Duration.ofSeconds(3);
    /** Rules, tools and about six exchanges. A larger one would not fit in 6 GB of graphics memory. */
    private static final int CONTEXT_TOKENS = 8_192;
    private static final int MAX_ANSWER_TOKENS = 500;
    /** Low: the answers must repeat what the tools say. */
    private static final double TEMPERATURE = 0.2;
    /** Loading the model takes seconds, or minutes from a hard disk, so it stays in memory between two messages. */
    private static final String KEEP_LOADED = "2h";
    private static final Duration LOAD_TIMEOUT = Duration.ofMinutes(10);

    private static final Logger log = LoggerFactory.getLogger(OllamaChatModel.class);

    private final AtomicBoolean isPreparing = new AtomicBoolean();
    private final ObjectMapper objectMapper;
    private final AppProperties.Chat settings;
    private final HttpClient httpClient;

    public OllamaChatModel(ObjectMapper objectMapper, AppProperties properties) {
        this.objectMapper = objectMapper;
        this.settings = properties.getChat();
        this.httpClient = HttpClient.newBuilder().connectTimeout(CONNECT_TIMEOUT).build();
    }

    @Override
    public boolean isConfigured() {
        return StringUtils.hasText(settings.getModelUrl()) && StringUtils.hasText(settings.getModel());
    }

    /** Ollama gives up loading when a question is abandoned, so the load has a request of its own. */
    @Override
    @EventListener(ApplicationReadyEvent.class)
    public void prepare() {
        if (!isConfigured() || !isPreparing.compareAndSet(false, true)) {
            return;
        }
        httpClient.sendAsync(request(payload(List.of(), List.of()), LOAD_TIMEOUT),
                HttpResponse.BodyHandlers.discarding()).whenComplete((response, failure) -> {
                    isPreparing.set(false);
                    if (failure == null && response.statusCode() == 200) {
                        log.info("The model of the assistant is ready");
                    } else {
                        log.warn("The model of the assistant is not ready: {}", failure == null
                                ? "status " + response.statusCode() : failure.getClass().getSimpleName());
                    }
                });
    }

    private HttpRequest request(String payload, Duration timeout) {
        return HttpRequest.newBuilder(URI.create(settings.getModelUrl().trim() + "/api/chat"))
                .timeout(timeout)
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(payload))
                .build();
    }

    @Override
    public ModelReply reply(List<ModelMessage> messages, List<ToolSpec> tools, Consumer<String> onText) {
        if (!isConfigured()) {
            throw new ChatModelException("No chat model is configured");
        }
        HttpRequest request = request(payload(messages, tools), settings.getTimeout());
        long deadline = System.nanoTime() + settings.getTimeout().toNanos();
        HttpResponse<InputStream> response;
        try {
            response = httpClient.send(request, HttpResponse.BodyHandlers.ofInputStream());
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new ChatModelException("Interrupted");
        } catch (IOException ex) {
            throw new ChatModelException("The chat model is unreachable: " + ex.getClass().getSimpleName());
        }
        return read(response, deadline, onText);
    }

    /** The timeout of the request stops at the first byte: the rest of the answer needs its own. */
    private ModelReply read(HttpResponse<InputStream> response, long deadline, Consumer<String> onText) {
        AtomicBoolean isFinished = new AtomicBoolean();
        InputStream body = response.body();
        CompletableFuture<Void> watchdog = CompletableFuture.runAsync(() -> {
            if (!isFinished.get()) {
                closeQuietly(body);
            }
        }, CompletableFuture.delayedExecutor(Math.max(1, deadline - System.nanoTime()), TimeUnit.NANOSECONDS));
        try (body; BufferedReader lines = new BufferedReader(new InputStreamReader(body, StandardCharsets.UTF_8))) {
            if (response.statusCode() != 200) {
                throw new ChatModelException("The chat model answered " + response.statusCode());
            }
            StringBuilder text = new StringBuilder();
            List<ToolCall> toolCalls = new ArrayList<>();
            for (String line = lines.readLine(); line != null; line = lines.readLine()) {
                if (line.isBlank()) {
                    continue;
                }
                JsonNode part = parse(line);
                if (part.hasNonNull("error")) {
                    throw new ChatModelException("The chat model failed while answering");
                }
                String written = part.path("message").path("content").asString("");
                if (!written.isEmpty()) {
                    text.append(written);
                    onText.accept(written);
                }
                for (JsonNode call : part.path("message").path("tool_calls")) {
                    toolCalls.add(new ToolCall(
                            call.path("function").path("name").asString(""), arguments(call.path("function"))));
                }
                if (part.path("done").asBoolean(false)) {
                    return new ModelReply(text.toString(), toolCalls);
                }
            }
            throw new ChatModelException("The chat model stopped before the end");
        } catch (IOException ex) {
            throw new ChatModelException("The chat model was cut off or too slow");
        } finally {
            isFinished.set(true);
            watchdog.cancel(false);
        }
    }

    private JsonNode parse(String line) {
        try {
            return objectMapper.readTree(line);
        } catch (RuntimeException ex) {
            throw new ChatModelException("The chat model gave an unreadable answer");
        }
    }

    /** Usually an object, but some models write it as a text. */
    private JsonNode arguments(JsonNode function) {
        JsonNode arguments = function.path("arguments");
        if (arguments.isString()) {
            arguments = parse(arguments.asString());
        }
        return arguments.isObject() ? arguments : objectMapper.createObjectNode();
    }

    private String payload(List<ModelMessage> messages, List<ToolSpec> tools) {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("model", settings.getModel().trim());
        payload.put("messages", messages.stream().map(OllamaChatModel::toJson).toList());
        if (!tools.isEmpty()) {
            payload.put("tools", tools.stream().map(tool -> Map.of(
                    "type", "function",
                    "function", Map.of(
                            "name", tool.name(),
                            "description", tool.description(),
                            "parameters", tool.parameters()))).toList());
        }
        payload.put("stream", true);
        payload.put("think", false);
        payload.put("keep_alive", KEEP_LOADED);
        payload.put("options", Map.of(
                "num_ctx", CONTEXT_TOKENS, "num_predict", MAX_ANSWER_TOKENS, "temperature", TEMPERATURE));
        return objectMapper.writeValueAsString(payload);
    }

    private static Map<String, Object> toJson(ModelMessage message) {
        Map<String, Object> json = new LinkedHashMap<>();
        json.put("role", message.role().name().toLowerCase(Locale.ROOT));
        json.put("content", message.text());
        if (!message.toolCalls().isEmpty()) {
            json.put("tool_calls", message.toolCalls().stream().map(call -> Map.of(
                    "function", Map.of("name", call.name(), "arguments", call.arguments()))).toList());
        }
        if (message.toolName() != null) {
            json.put("tool_name", message.toolName());
        }
        return json;
    }

    private static void closeQuietly(InputStream body) {
        try {
            body.close();
        } catch (IOException ex) {
            // Nothing left to close.
        }
    }
}
