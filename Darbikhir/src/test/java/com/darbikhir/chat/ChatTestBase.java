package com.darbikhir.chat;

import com.darbikhir.chat.model.ChatModel;
import com.darbikhir.chat.model.ModelMessage;
import com.darbikhir.chat.model.ModelReply;
import com.darbikhir.chat.model.ToolCall;
import com.darbikhir.chat.model.ToolSpec;
import com.darbikhir.place.service.PlaceProvider;
import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.support.TestImages;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.nio.charset.StandardCharsets;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Deque;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.asyncDispatch;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.request;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** A chat whose model plays the answers prepared by the test, and the helpers to talk to it. */
@Import(ChatTestBase.ScriptedModelConfiguration.class)
abstract class ChatTestBase extends ApiIntegrationTest {

    /** Plays the answers prepared by the test, and keeps what the chat sent to the model. */
    static class ScriptedModel implements ChatModel {

        final Deque<ModelReply> replies = new ArrayDeque<>();
        final List<List<ModelMessage>> received = new ArrayList<>();
        boolean isConfigured = true;
        RuntimeException failure;
        CountDownLatch pause;
        int preparations;
        List<String> offered = List.of();

        @Override
        public void prepare() {
            preparations++;
        }

        @Override
        public boolean isConfigured() {
            return isConfigured;
        }

        @Override
        public ModelReply reply(List<ModelMessage> messages, List<ToolSpec> tools, Consumer<String> onText) {
            received.add(List.copyOf(messages));
            offered = tools.stream().map(ToolSpec::name).toList();
            if (pause != null) {
                try {
                    assertThat(pause.await(10, TimeUnit.SECONDS)).isTrue();
                } catch (InterruptedException ex) {
                    throw new IllegalStateException(ex);
                }
            }
            if (failure != null) {
                throw failure;
            }
            ModelReply reply = replies.isEmpty() ? new ModelReply("", List.of()) : replies.removeFirst();
            onText.accept(reply.text());
            return reply;
        }

        String lastToolResult() {
            return received.getLast().stream().filter(message -> message.role() == ModelMessage.Role.TOOL)
                    .reduce((first, second) -> second).orElseThrow().text();
        }
    }

    @TestConfiguration
    static class ScriptedModelConfiguration {

        @Bean
        @Primary
        ScriptedModel scriptedModel() {
            return new ScriptedModel();
        }
    }

    protected record Event(String name, JsonNode data) {
    }

    @Autowired
    protected ScriptedModel model;

    @Autowired
    protected ObjectMapper objectMapper;

    @MockitoBean
    protected PlaceProvider placeProvider;

    protected Member owner;
    protected Member member;
    protected String conversationId;

    @BeforeEach
    void setUpChat() {
        model.replies.clear();
        model.received.clear();
        model.isConfigured = true;
        model.failure = null;
        model.pause = null;
        conversationId = null;
        owner = member("Karim", "OWNER");
        member = member("Sara");
        when(placeProvider.search(any(), any())).thenReturn(List.of());
        // The listings of the other tests would be found too.
        jdbc.update("UPDATE listings SET status = 'ARCHIVED'");
    }

    protected void calls(String tool, String arguments) {
        model.replies.add(new ModelReply("", List.of(new ToolCall(tool, objectMapper.readTree(arguments)))));
    }

    protected void says(String text) {
        model.replies.add(new ModelReply(text, List.of()));
    }

    /** Shows one listing, then lets the model prepare an action. */
    protected JsonNode proposed(String tool, String arguments) throws Exception {
        calls("search_listings", "{\"place\": \"Hay Hassani\"}");
        ask("un logement à Hay Hassani");
        calls(tool, arguments);
        return only(ask("oui, celle-ci"), "confirmation");
    }

    protected static String valueOf(JsonNode confirmation, String field) {
        return confirmation.path("fields").valueStream().filter(node -> node.path("field").asString().equals(field))
                .findFirst().orElseThrow().path("value").asString();
    }

    protected JsonNode edited(JsonNode confirmation, String values) throws Exception {
        return objectMapper.readTree(change(member, decisionPath(confirmation), "{\"values\": " + values + "}")
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8));
    }

    protected String decisionPath(JsonNode confirmation) {
        return "/chat/conversations/" + conversationId + "/confirmations/"
                + confirmation.path("confirmationId").asString();
    }

    protected List<Event> ask(String text) throws Exception {
        return ask(member, text);
    }

    protected List<Event> ask(Member asking, String text) throws Exception {
        List<Event> events = eventsOf(create(asking, "/chat/messages", message(text))
                .andExpect(request().asyncStarted()).andReturn());
        conversationId = only(events, "started").path("conversationId").asString();
        return events;
    }

    protected String message(String text) {
        return objectMapper.writeValueAsString(objectMapper.createObjectNode()
                .put("conversationId", conversationId).put("text", text));
    }

    protected List<Event> eventsOf(MvcResult started) throws Exception {
        String body = mockMvc.perform(asyncDispatch(started)).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8);
        return Arrays.stream(body.split("\n\n")).filter(block -> !block.isBlank()).map(block -> {
            String[] lines = block.split("\n");
            return new Event(lines[0].substring("event:".length()),
                    objectMapper.readTree(lines[1].substring("data:".length())));
        }).toList();
    }

    protected static List<JsonNode> named(List<Event> events, String name) {
        return events.stream().filter(event -> event.name().equals(name)).map(Event::data).toList();
    }

    protected static JsonNode only(List<Event> events, String name) {
        List<JsonNode> found = named(events, name);
        assertThat(found).as(name).hasSize(1);
        return found.getFirst();
    }

    protected static String textOf(List<Event> events) {
        return String.join("", named(events, "text").stream().map(data -> data.path("text").asString()).toList());
    }

    protected static List<String> idsOf(JsonNode listings) {
        return listings.path("listings").valueStream().map(listing -> listing.path("id").asString()).toList();
    }

    protected String listing(String district, double lat, double lng, int price, String type, int bedrooms)
            throws Exception {
        return listing(district, "Casablanca", lat, lng, price, type, bedrooms);
    }

    protected String listing(
            String district, String city, double lat, double lng, int price, String type, int bedrooms)
            throws Exception {
        String id = idOf(create(owner, "/listings", """
                {"title": "Logement", "description": "Une description assez longue.", "city": "%s",
                 "district": "%s", "latitude": %s, "longitude": %s, "price": %d, "propertyType": "%s",
                 "rentalType": "LONG_TERM", "bedrooms": %d, "bathrooms": 1, "area": 60, "furnished": false}
                """.formatted(city, district, lat, lng, price, type, bedrooms)));
        publish(id);
        return id;
    }

    protected void publish(String id) throws Exception {
        upload(owner, "/listings/" + id + "/images", TestImages.png(120, 80)).andExpect(status().isCreated());
        create(owner, "/listings/" + id + "/publish", null).andExpect(status().isOk());
    }
}
