package com.darbikhir.chat.model;

import com.darbikhir.config.AppProperties;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class OllamaChatModelTests {

    private final ObjectMapper objectMapper = new ObjectMapper();
    private final AtomicReference<String> received = new AtomicReference<>();
    private final List<String> written = new ArrayList<>();
    private final AtomicInteger requests = new AtomicInteger();
    private HttpServer server;
    private int status = 200;
    private String answer = "";
    private boolean staysOpen;

    @BeforeEach
    void start() throws IOException {
        server = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0), 0);
        server.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
        server.createContext("/api/chat", exchange -> {
            requests.incrementAndGet();
            received.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            exchange.sendResponseHeaders(status, 0);
            OutputStream body = exchange.getResponseBody();
            body.write(answer.getBytes(StandardCharsets.UTF_8));
            body.flush();
            if (!staysOpen) {
                body.close();
            }
        });
        server.start();
    }

    @AfterEach
    void stop() {
        server.stop(0);
    }

    @Test
    void theTextIsStreamedAndTheToolsAreRead() {
        answer = """
                {"message":{"role":"assistant","content":"Bon"},"done":false}
                {"message":{"role":"assistant","content":"jour é"},"done":false}
                {"message":{"content":"","tool_calls":[{"function":{"name":"find_place","arguments":{"name":"EMSI"}}}]},"done":false}
                {"message":{"content":""},"done":true}
                """;
        JsonNode schema = objectMapper.readTree("{\"type\":\"object\"}");
        ModelReply reply = model(Duration.ofSeconds(5)).reply(
                List.of(ModelMessage.system("Règles"), ModelMessage.user("Où est l'EMSI ?"),
                        ModelMessage.toolResult("find_place", "{}")),
                List.of(new ToolSpec("find_place", "Finds a place", schema)), written::add);

        assertThat(written).containsExactly("Bon", "jour é");
        assertThat(reply.text()).isEqualTo("Bonjour é");
        assertThat(reply.toolCalls()).singleElement().satisfies(call -> {
            assertThat(call.name()).isEqualTo("find_place");
            assertThat(call.arguments().path("name").asString()).isEqualTo("EMSI");
        });
        JsonNode sent = objectMapper.readTree(received.get());
        assertThat(sent.path("model").asString()).isEqualTo("test-model");
        assertThat(sent.path("think").asBoolean(true)).isFalse();
        assertThat(sent.at("/options/num_ctx").asInt()).isEqualTo(8192);
        assertThat(sent.at("/messages/1/content").asString()).isEqualTo("Où est l'EMSI ?");
        assertThat(sent.at("/messages/2/tool_name").asString()).isEqualTo("find_place");
        assertThat(sent.at("/tools/0/function/name").asString()).isEqualTo("find_place");
    }

    @Test
    void failuresNeverRepeatTheMessage() {
        status = 404;
        answer = "{\"error\":\"model not found\"}";
        assertFails("answered 404");
        status = 200;
        answer = "{\"error\":\"out of memory\"}\n";
        assertFails("failed while answering");
        answer = "not json\n";
        assertFails("unreadable");
        answer = "{\"message\":{\"content\":\"Bon\"},\"done\":false}\n";
        assertFails("stopped before the end");
        server.stop(0);
        assertFails("unreachable");
    }

    @Test
    void anAnswerThatNeverEndsIsCutOff() {
        staysOpen = true;
        answer = "{\"message\":{\"content\":\"Bon\"},\"done\":false}\n";
        long start = System.nanoTime();
        assertThatThrownBy(() -> ask(Duration.ofMillis(700))).isInstanceOf(ChatModelException.class);
        assertThat(Duration.ofNanos(System.nanoTime() - start)).isLessThan(Duration.ofSeconds(5));
    }

    @Test
    void theModelIsLoadedOnceInTheBackgroundWithTheSameContext() throws Exception {
        staysOpen = true;
        OllamaChatModel model = model(Duration.ofSeconds(5));
        model.prepare();
        model.prepare();
        for (int i = 0; i < 100 && received.get() == null; i++) {
            Thread.sleep(20);
        }
        JsonNode sent = objectMapper.readTree(received.get());
        assertThat(sent.path("messages").size()).isZero();
        // Another size would make Ollama load the model again for the first question.
        assertThat(sent.at("/options/num_ctx").asInt()).isEqualTo(8192);
        Thread.sleep(200);
        assertThat(requests).hasValue(1);
    }

    @Test
    void withoutAnAddressTheModelIsOff() {
        assertThat(new OllamaChatModel(objectMapper, new AppProperties()).isConfigured()).isFalse();
    }

    private void assertFails(String reason) {
        assertThatThrownBy(() -> ask(Duration.ofSeconds(5)))
                .isInstanceOf(ChatModelException.class).hasMessageContaining(reason)
                .hasMessageNotContaining("mon secret");
    }

    private void ask(Duration timeout) {
        model(timeout).reply(List.of(ModelMessage.user("mon secret")), List.of(), written::add);
    }

    private OllamaChatModel model(Duration timeout) {
        AppProperties properties = new AppProperties();
        properties.getChat().setModelUrl("http://127.0.0.1:" + server.getAddress().getPort());
        properties.getChat().setModel("test-model");
        properties.getChat().setTimeout(timeout);
        return new OllamaChatModel(objectMapper, properties);
    }
}
