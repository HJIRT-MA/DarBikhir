package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ChatDecisionRequest;
import com.darbikhir.chat.dto.ChatDecisionResponse;
import com.darbikhir.chat.dto.ChatEvent;
import com.darbikhir.chat.dto.ChatEvent.Confirmation;
import com.darbikhir.chat.dto.ChatEvent.Failed.Reason;
import com.darbikhir.chat.dto.ChatMessageRequest;
import com.darbikhir.chat.model.ChatModel;
import com.darbikhir.chat.model.ChatModelException;
import com.darbikhir.chat.model.ModelMessage;
import com.darbikhir.chat.model.ModelReply;
import com.darbikhir.chat.model.ToolCall;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.exception.ServiceUnavailableException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.text.PlainText;
import com.darbikhir.deal.dto.ConversationRequest;
import com.darbikhir.deal.service.ConversationService;
import com.darbikhir.listing.service.ListingService;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.io.ClassPathResource;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;

/**
 * Answers the member with a language model that can only act through {@link ChatTools}.
 * Not transactional: a slow model never holds a database connection. The texts are never logged.
 */
@Service
public class ChatService {

    private static final Logger log = LoggerFactory.getLogger(ChatService.class);
    private static final String RULES_FILE = "chat/system-prompt.txt";
    private static final ZoneId MOROCCO = ZoneId.of("Africa/Casablanca");
    private static final int MAX_ROUNDS = 4;
    private static final int MAX_TOOLS_PER_ROUND = 3;
    /** One graphics card answers: a longer queue would only make everyone wait. */
    private static final int MAX_SIMULTANEOUS = 2;
    private static final Duration MAX_WAIT = Duration.ofSeconds(40);

    private final ChatModel model;
    private final ChatTools tools;
    private final SentenceReader sentenceReader;
    private final ChatConversations conversations;
    private final UserService userService;
    private final ListingService listingService;
    private final ConversationService dealConversations;
    private final MemberRateLimiter rateLimiter;
    private final ObjectMapper objectMapper;
    private final String rules;
    private final Semaphore slots = new Semaphore(MAX_SIMULTANEOUS, true);

    ChatService(
            ChatModel model,
            ChatTools tools,
            SentenceReader sentenceReader,
            ChatConversations conversations,
            UserService userService,
            ListingService listingService,
            ConversationService dealConversations,
            MemberRateLimiter rateLimiter,
            ObjectMapper objectMapper) {
        this.model = model;
        this.tools = tools;
        this.sentenceReader = sentenceReader;
        this.conversations = conversations;
        this.userService = userService;
        this.listingService = listingService;
        this.dealConversations = dealConversations;
        this.rateLimiter = rateLimiter;
        this.objectMapper = objectMapper;
        try {
            this.rules = new ClassPathResource(RULES_FILE).getContentAsString(StandardCharsets.UTF_8);
        } catch (IOException ex) {
            throw new UncheckedIOException("Cannot read " + RULES_FILE, ex);
        }
    }

    /** An accepted message. {@link #answer} must follow, whatever happens, or the conversation stays closed. */
    public record Question(ChatConversationHandle handle, String text, Jwt jwt) {
    }

    /** Hides the conversation from the controller. */
    public static final class ChatConversationHandle {

        private final ChatConversation conversation;

        private ChatConversationHandle(ChatConversation conversation) {
            this.conversation = conversation;
        }
    }

    /** Checks the member, the limits and the conversation, so that a refusal is an ordinary error answer. */
    public Question ask(ChatMessageRequest request, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        String text = PlainText.require(request.text(), "Text");
        if (!model.isConfigured() && sentenceReader.search(text, jwt).isEmpty()) {
            throw new ServiceUnavailableException("DarAI is not available");
        }
        ChatConversation conversation = request.conversationId() == null
                ? conversations.start(userId) : conversations.require(request.conversationId(), userId);
        if (!conversation.tryStart()) {
            throw new ConflictException("DarAI is still answering");
        }
        try {
            rateLimiter.acquire(userId, MemberAction.CHAT);
        } catch (RuntimeException ex) {
            conversation.finish();
            throw ex;
        }
        if (!Boolean.TRUE.equals(request.suggested())) {
            ReplyLanguage.of(text).ifPresent(conversation::speak);
        }
        return new Question(new ChatConversationHandle(conversation), text, jwt);
    }

    /** Writes the answer. The events stop when {@code events} throws, for example because the member left. */
    public void answer(Question question, Consumer<ChatEvent> events) {
        ChatConversation conversation = question.handle().conversation;
        boolean hasSlot = false;
        try {
            events.accept(new ChatEvent.Started(conversation.id()));
            hasSlot = slots.tryAcquire(MAX_WAIT.toMillis(), TimeUnit.MILLISECONDS);
            if (!hasSlot) {
                events.accept(new ChatEvent.Failed(Reason.ASSISTANT_BUSY));
                return;
            }
            converse(conversation, question.text(), question.jwt(), events);
            events.accept(new ChatEvent.Finished());
        } catch (ChatModelException ex) {
            log.warn("DarAI did not answer: {}", ex.getMessage());
            model.prepare();
            events.accept(new ChatEvent.Failed(Reason.ASSISTANT_UNAVAILABLE));
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
        } finally {
            if (hasSlot) {
                slots.release();
            }
            conversation.finish();
        }
    }

    private void converse(ChatConversation conversation, String text, Jwt jwt, Consumer<ChatEvent> events) {
        AnswerGuard guard = new AnswerGuard(written -> events.accept(new ChatEvent.Text(written)));
        List<ModelMessage> history = conversation.history();
        history.forEach(message -> guard.trust(message.text()));
        guard.trust(text);

        List<ModelMessage> turn = new ArrayList<>(List.of(ModelMessage.user(text)));
        Set<String> done = new HashSet<>();
        boolean hasResult = false;
        for (int round = 1; round <= MAX_ROUNDS; round++) {
            String situation = situation(conversation);
            guard.trust(situation);
            List<ModelMessage> messages = new ArrayList<>(List.of(ModelMessage.system(situation)));
            messages.addAll(history);
            messages.addAll(turn);
            boolean isLast = round == MAX_ROUNDS;
            ModelReply reply;
            try {
                reply = model.reply(messages, isLast ? List.of() : tools.specs(), guard);
            } catch (ChatModelException ex) {
                if (round > 1 || !guard.accepted().isEmpty()) {
                    throw ex;
                }
                reply = withoutModel(text, jwt, ex);
            }
            guard.flush();
            turn.add(ModelMessage.assistant(reply));
            if (reply.toolCalls().isEmpty()) {
                break;
            }
            List<String> answers = new ArrayList<>();
            List<ToolCall> calls = reply.toolCalls().stream().limit(MAX_TOOLS_PER_ROUND).toList();
            for (ToolCall call : calls) {
                String result;
                if (done.add(call.name() + call.arguments())) {
                    events.accept(new ChatEvent.Working(call.name()));
                    ChatTools.Result run = tools.run(call, text, conversation, jwt, events);
                    result = run.text();
                    if (run.answer() != null) {
                        answers.add(run.answer());
                    }
                    hasResult = true;
                } else {
                    result = "{\"error\":\"Already done. Answer the user now\"}";
                }
                guard.trust(result);
                turn.add(ModelMessage.toolResult(call.name(), result));
            }
            if (answers.size() == calls.size()) {
                String answer = String.join("\n", answers);
                events.accept(new ChatEvent.Text(guard.accepted().isEmpty() ? answer : "\n" + answer));
                turn.add(ModelMessage.assistant(new ModelReply(answer, List.of())));
                conversation.remember(turn);
                log(conversation, done);
                return;
            }
        }
        if (guard.accepted().isEmpty()) {
            ReplyLanguage language = conversation.language();
            events.accept(new ChatEvent.Text(hasResult ? language.found() : language.misunderstood()));
        }
        conversation.remember(turn);
        log(conversation, done);
    }

    /** The model is off or too slow: a sentence that describes a home is still searched. */
    private ModelReply withoutModel(String text, Jwt jwt, ChatModelException failure) {
        ToolCall search = sentenceReader.search(text, jwt).orElseThrow(() -> failure);
        log.warn("DarAI searched without its model: {}", failure.getMessage());
        model.prepare();
        return new ModelReply("", List.of(search));
    }

    private static void log(ChatConversation conversation, Set<String> toolCalls) {
        log.info("SECURITY_AUDIT event=CHAT_ANSWERED conversationId={} tools={}", conversation.id(), toolCalls.size());
    }

    /** The rules, then what the server knows for sure: the model does not have to remember it. */
    private String situation(ChatConversation conversation) {
        StringBuilder text = new StringBuilder(rules)
                .append("\nToday is ").append(LocalDate.now(MOROCCO)).append('.')
                .append("\nCurrent search: ").append(describe(conversation.criteria()))
                .append("\nListings on the screen: ");
        if (conversation.shown().isEmpty()) {
            text.append("none.");
        } else {
            text.append(objectMapper.writeValueAsString(ChatTools.summaries(
                    conversation.shown(), conversation.criteria().place() != null)));
        }
        return text.append("\nAnswer only in ").append(conversation.language().instruction()).append('.').toString();
    }

    private static String describe(ListingCriteria criteria) {
        List<String> parts = new ArrayList<>();
        if (criteria.place() != null) {
            parts.add("place " + ChatTools.nameOf(criteria.place()));
        }
        if (criteria.minPrice() != null) {
            parts.add("from " + criteria.minPrice().toPlainString() + " DH");
        }
        if (criteria.maxPrice() != null) {
            parts.add("up to " + criteria.maxPrice().toPlainString() + " DH");
        }
        if (criteria.propertyType() != null) {
            parts.add(criteria.propertyType().name());
        }
        if (criteria.rentalType() != null) {
            parts.add(criteria.rentalType().name());
        }
        if (criteria.bedrooms() != null) {
            parts.add("exactly " + criteria.bedrooms() + " bedrooms");
        }
        if (criteria.minBedrooms() != null) {
            parts.add("at least " + criteria.minBedrooms() + " bedrooms");
        }
        if (criteria.furnished() != null) {
            parts.add(criteria.furnished() ? "furnished" : "not furnished");
        }
        criteria.features().forEach(feature -> parts.add(feature.name()));
        return parts.isEmpty() ? "none." : String.join(", ", parts) + ".";
    }

    // --- The member confirms ---

    /** The only place where DarAI changes something, on a tap of the member and never on a sentence. */
    public ChatDecisionResponse decide(
            UUID conversationId, UUID confirmationId, ChatDecisionRequest decision, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        ChatConversation conversation = conversations.require(conversationId, userId);
        Confirmation confirmation = conversation.takeConfirmation(confirmationId)
                .orElseThrow(() -> new ResourceNotFoundException("Confirmation not found"));
        UUID listingId = confirmation.listing().id();
        UUID dealConversationId = null;
        if (decision.accepted()) {
            try {
                switch (confirmation.action()) {
                    case SAVE_FAVORITE -> listingService.addFavorite(listingId, jwt);
                    case CONTACT_OWNER -> dealConversationId = dealConversations.contact(new ConversationRequest(
                            listingId, StringUtils.hasText(decision.message())
                            ? decision.message().trim() : confirmation.message()), jwt).id();
                }
            } catch (RuntimeException ex) {
                conversation.giveBack(confirmation);
                throw ex;
            }
        }
        conversation.remember(List.of(ModelMessage.system("The user "
                + (decision.accepted() ? "confirmed" : "refused") + " this action: " + confirmation.action()
                + ", listing " + listingId)));
        return new ChatDecisionResponse(decision.accepted(), dealConversationId);
    }

    public void forget(UUID conversationId, Jwt jwt) {
        conversations.delete(conversationId, userService.requireActiveUser(jwt).getId());
    }
}
