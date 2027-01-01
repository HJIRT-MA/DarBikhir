package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ChatDecisionRequest;
import com.darbikhir.chat.dto.ChatDecisionResponse;
import com.darbikhir.chat.dto.ChatDecisionResponse.Next;
import com.darbikhir.chat.dto.ChatEditRequest;
import com.darbikhir.chat.dto.ChatEditResponse;
import com.darbikhir.chat.dto.ChatEvent;
import com.darbikhir.chat.dto.ChatEvent.Failed.Reason;
import com.darbikhir.chat.dto.ChatMessageRequest;
import com.darbikhir.chat.model.ChatModel;
import com.darbikhir.chat.model.ChatModelException;
import com.darbikhir.chat.model.ModelMessage;
import com.darbikhir.chat.model.ModelReply;
import com.darbikhir.chat.model.ToolCall;
import com.darbikhir.chat.model.ToolSpec;
import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ForbiddenOperationException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.exception.ServiceUnavailableException;
import com.darbikhir.common.exception.TooManyRequestsException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.text.PlainText;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.io.ClassPathResource;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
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
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;
import java.util.stream.Stream;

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
    private final ActionReader actionReader;
    private final ActionDesk desk;
    private final ReadyAnswers answers;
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
            ActionReader actionReader,
            ActionDesk desk,
            ReadyAnswers answers,
            MemberRateLimiter rateLimiter,
            ObjectMapper objectMapper) {
        this.model = model;
        this.tools = tools;
        this.sentenceReader = sentenceReader;
        this.conversations = conversations;
        this.userService = userService;
        this.actionReader = actionReader;
        this.desk = desk;
        this.answers = answers;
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
        ChatConversation conversation = request.conversationId() == null
                ? null : conversations.require(request.conversationId(), userId);
        boolean isAnswer = conversation != null && conversation.pending() != null;
        if (!model.isConfigured() && !isAnswer && ActionReader.typeOf(text).isEmpty()
                && sentenceReader.search(text, jwt).isEmpty()) {
            throw new ServiceUnavailableException("DarAI is not available");
        }
        if (conversation == null) {
            conversation = conversations.start(userId);
        }
        if (!conversation.tryStart()) {
            throw new ConflictException("DarAI is still answering");
        }
        try {
            rateLimiter.acquire(userId, MemberAction.CHAT);
        } catch (RuntimeException ex) {
            conversation.finish();
            throw ex;
        }
        // A name or a text given as an answer may be in another language.
        if (!Boolean.TRUE.equals(request.suggested()) && !isAnswer) {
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
            if (!prepareAction(conversation, question.text(), question.jwt(), events)) {
                converse(conversation, question.text(), question.jwt(), events);
            }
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

    /** An answer to a question of DarAI, or an order that needs no model to be understood. */
    private boolean prepareAction(
            ChatConversation conversation, String text, Jwt jwt, Consumer<ChatEvent> events) {
        ActionDesk.Pending pending = conversation.pending();
        Optional<ActionReader.Order> order = pending == null || ActionReader.typeOf(text)
                .filter(type -> type != pending.draft().type()).isPresent()
                ? actionReader.read(text, jwt) : Optional.empty();
        ActionDesk.Reply reply;
        try {
            if (order.isPresent()) {
                ActionDraft draft = order.get().draft();
                reply = order.get().targetName() == null ? desk.prepare(draft, conversation, jwt)
                        : desk.prepareFor(draft, order.get().targetName(), conversation, jwt);
            } else if (pending != null) {
                reply = desk.answer(pending, text, conversation, jwt);
            } else {
                return false;
            }
        } catch (ResourceNotFoundException | ForbiddenOperationException | BusinessRuleException
                | TooManyRequestsException ex) {
            conversation.await(null);
            reply = new ActionDesk.Reply(desk.explained(ex, null, conversation.language()).getMessage(), List.of());
        }
        reply.events().forEach(events);
        events.accept(new ChatEvent.Text(reply.text()));
        conversation.talkAbout(ActionTools.topicsOf(text));
        conversation.remember(List.of(
                ModelMessage.user(text), ModelMessage.assistant(new ModelReply(reply.text(), List.of()))));
        log(conversation, Set.of());
        return true;
    }

    private void converse(ChatConversation conversation, String text, Jwt jwt, Consumer<ChatEvent> events) {
        AnswerGuard guard = new AnswerGuard(written -> events.accept(new ChatEvent.Text(written)));
        List<ModelMessage> history = conversation.history();
        history.forEach(message -> guard.trust(message.text()));
        guard.trust(text);

        List<ModelMessage> turn = new ArrayList<>(List.of(ModelMessage.user(text)));
        Set<String> done = new HashSet<>();
        boolean hasResult = false;
        conversation.talkAbout(ActionTools.topicsOf(text));
        List<ToolSpec> offered = tools.specs(conversation.topics());
        for (int round = 1; round <= MAX_ROUNDS; round++) {
            String situation = situation(conversation);
            guard.trust(situation);
            List<ModelMessage> messages = new ArrayList<>(List.of(ModelMessage.system(situation)));
            messages.addAll(history);
            messages.addAll(turn);
            boolean isLast = round == MAX_ROUNDS;
            ModelReply reply;
            try {
                reply = model.reply(messages, isLast ? List.of() : offered, guard);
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

    /** Runs what the card showed, on a tap of the member and never on a sentence. A second tap finds nothing. */
    public ChatDecisionResponse decide(
            UUID conversationId, UUID confirmationId, ChatDecisionRequest decision, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        ChatConversation conversation = conversations.require(conversationId, userId);
        ReplyLanguage language = conversation.language();
        ActionDesk.Prepared prepared = take(conversation, confirmationId);
        ActionDraft draft = prepared.draft();
        if (!decision.accepted()) {
            tell(conversation, "The user refused this action: " + draft.type());
            return new ChatDecisionResponse(
                    false, answers.say(language, "card.cancelled"), null, null, null, null, List.of());
        }
        ActionRunner.Done done;
        try {
            done = desk.run(draft, jwt);
        } catch (RuntimeException ex) {
            conversation.giveBack(prepared);
            throw desk.explained(ex, draft.type(), language);
        }
        log.info("SECURITY_AUDIT event=CHAT_ACTION_DONE userId={} action={}", userId, draft.type());
        tell(conversation, "The user confirmed this action and it is done: " + draft.type());
        return new ChatDecisionResponse(true, answers.say(language, "done." + draft.type()),
                done.open() == null ? null : answers.say(language, "open." + done.open()), done.route(),
                done.draftListingId(),
                done.draftListingId() == null ? null : answers.say(language, "say.draftKept"),
                following(draft, conversation, jwt));
    }

    private List<Next> following(ActionDraft done, ChatConversation conversation, Jwt jwt) {
        return desk.following(done, conversation, jwt).map(reply -> Stream.concat(
                Stream.of(new ChatEvent.Text(reply.text())), reply.events().stream())
                .map(event -> new Next(event.name(), event)).toList()).orElse(List.of());
    }

    /** The changed action gets a new card: what the member confirms is always what they read. */
    public ChatEditResponse edit(UUID conversationId, UUID confirmationId, ChatEditRequest request, Jwt jwt) {
        ChatConversation conversation =
                conversations.require(conversationId, userService.requireActiveUser(jwt).getId());
        ActionDesk.Prepared prepared = take(conversation, confirmationId);
        ChatEditResponse changed;
        try {
            changed = desk.edit(prepared, request.values(), conversation, jwt);
        } catch (RuntimeException ex) {
            conversation.giveBack(prepared);
            throw ex;
        }
        if (changed.confirmation() == null) {
            conversation.giveBack(prepared);
        }
        return changed;
    }

    private static ActionDesk.Prepared take(ChatConversation conversation, UUID confirmationId) {
        return conversation.takeConfirmation(confirmationId)
                .orElseThrow(() -> new ResourceNotFoundException("Confirmation not found"));
    }

    private static void tell(ChatConversation conversation, String fact) {
        conversation.remember(List.of(ModelMessage.system(fact)));
    }

    public void forget(UUID conversationId, Jwt jwt) {
        conversations.delete(conversationId, userService.requireActiveUser(jwt).getId());
    }
}
