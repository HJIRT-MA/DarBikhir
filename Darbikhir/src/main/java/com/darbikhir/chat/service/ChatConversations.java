package com.darbikhir.chat.service;

import com.darbikhir.common.exception.ResourceNotFoundException;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;

/** The conversations of the last hour. They belong to one instance of the backend and disappear with it. */
@Component
class ChatConversations {

    private static final Duration KEPT = Duration.ofHours(1);
    private static final int MAX_PER_MEMBER = 3;

    private final ConcurrentMap<UUID, ChatConversation> conversations = new ConcurrentHashMap<>();

    ChatConversation start(UUID userId) {
        ChatConversation conversation = new ChatConversation(userId, Instant.now());
        conversations.put(conversation.id(), conversation);
        List<ChatConversation> mine = conversations.values().stream()
                .filter(other -> other.belongsTo(userId) && other != conversation)
                .sorted(Comparator.comparing(ChatConversation::lastUsed).reversed())
                .toList();
        mine.stream().skip(MAX_PER_MEMBER - 1).forEach(old -> conversations.remove(old.id()));
        return conversation;
    }

    /** The conversation of another member is reported as missing. */
    ChatConversation require(UUID conversationId, UUID userId) {
        ChatConversation conversation = conversations.get(conversationId);
        if (conversation == null || !conversation.belongsTo(userId)) {
            throw new ResourceNotFoundException("Conversation not found");
        }
        conversation.touch(Instant.now());
        return conversation;
    }

    void delete(UUID conversationId, UUID userId) {
        conversations.remove(require(conversationId, userId).id());
    }

    @Scheduled(fixedDelayString = "PT10M", initialDelayString = "PT10M")
    void forgetOld() {
        Instant limit = Instant.now().minus(KEPT);
        conversations.values().removeIf(conversation -> conversation.lastUsed().isBefore(limit));
    }
}
