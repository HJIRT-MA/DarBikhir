package com.darbikhir.chat.service;

import com.darbikhir.chat.service.ActionDesk.Prepared;
import com.darbikhir.chat.model.ModelMessage;
import com.darbikhir.explore.dto.ExploreListingPinDto;

import java.time.Instant;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * One conversation with the assistant, in memory only: the texts are neither stored nor logged.
 * Only one answer is written at a time, see {@link #tryStart()}.
 */
final class ChatConversation {

    private static final int MAX_TURNS = 6;
    private static final int MAX_SUGGESTIONS = 60;
    /** About 3,500 tokens: with the rules and the tools, the context of the model stays under its limit. */
    private static final int MAX_CHARACTERS = 9_000;
    private static final int MAX_CONFIRMATIONS = 5;

    private final UUID id = UUID.randomUUID();
    private final UUID ownerId;
    private final AtomicBoolean isAnswering = new AtomicBoolean();
    private final Deque<List<ModelMessage>> turns = new ArrayDeque<>();
    private final Map<UUID, Prepared> confirmations = new LinkedHashMap<>();

    private volatile Instant lastUsed;
    private ListingCriteria criteria = ListingCriteria.NONE;
    private List<ExploreListingPinDto> shown = List.of();
    private List<ActionTarget> items = List.of();
    private Set<ActionTools.Topic> topics = Set.of();
    private final Map<String, ListingCriteria> suggestions = new LinkedHashMap<>() {
        @Override
        protected boolean removeEldestEntry(Map.Entry<String, ListingCriteria> eldest) {
            return size() > MAX_SUGGESTIONS;
        }
    };
    private volatile ActionDesk.Pending pending;
    private ReplyLanguage language = ReplyLanguage.FRENCH;

    ChatConversation(UUID ownerId, Instant now) {
        this.ownerId = ownerId;
        this.lastUsed = now;
    }

    UUID id() {
        return id;
    }

    boolean belongsTo(UUID userId) {
        return ownerId.equals(userId);
    }

    Instant lastUsed() {
        return lastUsed;
    }

    void touch(Instant now) {
        lastUsed = now;
    }

    boolean tryStart() {
        return isAnswering.compareAndSet(false, true);
    }

    void finish() {
        isAnswering.set(false);
    }

    ListingCriteria criteria() {
        return criteria;
    }

    /** The listings on the screen, which the member may call "the second one". */
    List<ExploreListingPinDto> shown() {
        return shown;
    }

    void show(ListingCriteria searched, List<ExploreListingPinDto> listings) {
        criteria = searched;
        shown = List.copyOf(listings);
    }

    /** The last list that is not a search: posts, conversations, listings of the member... */
    List<ActionTarget> items() {
        return items;
    }

    void list(List<ActionTarget> targets) {
        items = List.copyOf(targets);
    }

    /** What the button of a suggestion searches, so that a tap gives what was counted. */
    Optional<ListingCriteria> suggestion(String text) {
        return Optional.ofNullable(suggestions.get(text));
    }

    void suggest(String text, ListingCriteria search) {
        suggestions.put(text, search);
    }

    /** What the member talks about: "the second one" keeps the subject of the last message. */
    Set<ActionTools.Topic> topics() {
        return topics;
    }

    void talkAbout(Set<ActionTools.Topic> subjects) {
        if (!subjects.isEmpty()) {
            topics = Set.copyOf(subjects);
        }
    }

    /** The question that the member has to answer, or null. */
    ActionDesk.Pending pending() {
        return pending;
    }

    void await(ActionDesk.Pending question) {
        pending = question;
    }

    ReplyLanguage language() {
        return language;
    }

    void speak(ReplyLanguage value) {
        // Short sentences in Darija often have no word that sets them apart from Arabic.
        if (value == ReplyLanguage.ARABIC && language == ReplyLanguage.DARIJA_ARABIC) {
            return;
        }
        language = value;
    }

    /** The oldest exchanges are forgotten first; the search and the listings shown are kept apart. */
    synchronized void remember(List<ModelMessage> turn) {
        turns.addLast(List.copyOf(turn));
        while (turns.size() > 1 && (turns.size() > MAX_TURNS || characters() > MAX_CHARACTERS)) {
            turns.removeFirst();
        }
    }

    synchronized List<ModelMessage> history() {
        List<ModelMessage> history = new ArrayList<>();
        turns.forEach(history::addAll);
        return history;
    }

    synchronized void ask(Prepared prepared) {
        confirmations.put(prepared.card().confirmationId(), prepared);
        if (confirmations.size() > MAX_CONFIRMATIONS) {
            confirmations.remove(confirmations.keySet().iterator().next());
        }
    }

    /** Each confirmation is answered once: a second tap finds nothing. */
    synchronized Optional<Prepared> takeConfirmation(UUID confirmationId) {
        return Optional.ofNullable(confirmations.remove(confirmationId));
    }

    /** After a failure, the member can try again. */
    synchronized void giveBack(Prepared prepared) {
        confirmations.put(prepared.card().confirmationId(), prepared);
    }

    private int characters() {
        return turns.stream().flatMap(List::stream).mapToInt(ModelMessage::length).sum();
    }
}
