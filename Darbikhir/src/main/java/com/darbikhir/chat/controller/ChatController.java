package com.darbikhir.chat.controller;

import com.darbikhir.chat.dto.ChatDecisionRequest;
import com.darbikhir.chat.dto.ChatDecisionResponse;
import com.darbikhir.chat.dto.ChatEditRequest;
import com.darbikhir.chat.dto.ChatEditResponse;
import com.darbikhir.chat.dto.ChatEvent;
import com.darbikhir.chat.dto.ChatMessageRequest;
import com.darbikhir.chat.service.ChatService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.annotation.PreDestroy;
import jakarta.validation.Valid;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.concurrent.DelegatingSecurityContextRunnable;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.io.IOException;
import java.time.Duration;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

@RestController
@RequestMapping("/api/v1/chat")
@Tag(name = "DarAI", description = "Chat that searches, explains the application and prepares actions, for signed-in members")
public class ChatController {

    private static final Logger log = LoggerFactory.getLogger(ChatController.class);
    /** Longer than several answers of the model: each of them has its own limit. */
    private static final Duration MAX_DURATION = Duration.ofMinutes(5);

    private final ChatService chatService;
    private final ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor();

    public ChatController(ChatService chatService) {
        this.chatService = chatService;
    }

    @PostMapping(path = "/messages", produces = {MediaType.TEXT_EVENT_STREAM_VALUE, MediaType.APPLICATION_JSON_VALUE})
    @Operation(summary = "Ask DarAI; the answer is a stream of server-sent events, see ChatEvent")
    public SseEmitter ask(@Valid @RequestBody ChatMessageRequest request, @AuthenticationPrincipal Jwt jwt) {
        ChatService.Question question = chatService.ask(request, jwt);
        SseEmitter emitter = new SseEmitter(MAX_DURATION.toMillis());
        // The tools need the roles of the member, on another thread.
        executor.execute(new DelegatingSecurityContextRunnable(() -> answer(question, emitter)));
        return emitter;
    }

    @PostMapping("/conversations/{id}/confirmations/{confirmationId}")
    @Operation(summary = "Accept or refuse an action prepared by DarAI; it can be answered once")
    public ChatDecisionResponse decide(
            @PathVariable UUID id,
            @PathVariable UUID confirmationId,
            @Valid @RequestBody ChatDecisionRequest decision,
            @AuthenticationPrincipal Jwt jwt) {
        return chatService.decide(id, confirmationId, decision, jwt);
    }

    @PutMapping("/conversations/{id}/confirmations/{confirmationId}")
    @Operation(summary = "Change the details of a prepared action; the answer is a new card, which replaces this one")
    public ChatEditResponse edit(
            @PathVariable UUID id,
            @PathVariable UUID confirmationId,
            @Valid @RequestBody ChatEditRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return chatService.edit(id, confirmationId, request, jwt);
    }

    @DeleteMapping("/conversations/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Forget a conversation; it is only kept in memory, one hour at most")
    public void forget(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        chatService.forget(id, jwt);
    }

    private void answer(ChatService.Question question, SseEmitter emitter) {
        try {
            chatService.answer(question, event -> send(emitter, event));
        } catch (MemberLeftException ex) {
            // Nobody reads the end of the answer.
        } catch (RuntimeException ex) {
            log.error("The answer of DarAI failed", ex);
            sendFailure(emitter);
        }
        emitter.complete();
    }

    private static void sendFailure(SseEmitter emitter) {
        try {
            send(emitter, new ChatEvent.Failed(ChatEvent.Failed.Reason.ASSISTANT_UNAVAILABLE));
        } catch (MemberLeftException ex) {
            // Nobody to tell.
        }
    }

    private static void send(SseEmitter emitter, ChatEvent event) {
        try {
            emitter.send(SseEmitter.event().name(event.name()).data(event, MediaType.APPLICATION_JSON));
        } catch (IOException | IllegalStateException ex) {
            throw new MemberLeftException(ex);
        }
    }

    /** Stops the answer when the connection is closed. */
    private static final class MemberLeftException extends RuntimeException {

        private MemberLeftException(Exception cause) {
            super(cause);
        }
    }

    @PreDestroy
    void stop() {
        executor.shutdownNow();
    }
}
