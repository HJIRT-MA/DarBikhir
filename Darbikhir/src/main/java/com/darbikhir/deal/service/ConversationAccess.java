package com.darbikhir.deal.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.deal.entity.Conversation;
import com.darbikhir.deal.repository.ContactBlockRepository;
import com.darbikhir.deal.repository.ConversationRepository;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Who may read or write in a conversation. Call it inside the transaction of the caller. */
@Component
class ConversationAccess {

    private final ConversationRepository conversationRepository;
    private final ContactBlockRepository blockRepository;
    private final UserService userService;

    ConversationAccess(
            ConversationRepository conversationRepository,
            ContactBlockRepository blockRepository,
            UserService userService) {
        this.conversationRepository = conversationRepository;
        this.blockRepository = blockRepository;
        this.userService = userService;
    }

    Participation read(UUID conversationId, Jwt jwt) {
        User me = userService.requireActiveUser(jwt);
        return asParticipant(conversationRepository.findById(conversationId), me);
    }

    /** Writes in the same conversation wait for each other. Load its offers and visits after this call. */
    Participation lock(UUID conversationId, Jwt jwt) {
        User me = userService.requireActiveUser(jwt);
        return asParticipant(conversationRepository.findLocked(conversationId), me);
    }

    void requireOpen(Participation participation) {
        requireNoBlock(participation.me(), participation.other());
        if (!participation.conversation().isOpenTo(participation.userId())) {
            throw new BusinessRuleException("This conversation is closed");
        }
    }

    /** Offers and visits also need a listing that is still published. */
    void requireOpenListing(Participation participation) {
        requireOpen(participation);
        if (!participation.conversation().getListing().isPublished()) {
            throw new BusinessRuleException("This listing is no longer available");
        }
    }

    void requireNoBlock(User me, User other) {
        if (!blockRepository.findBetween(me.getId(), List.of(other.getId())).isEmpty()) {
            throw new BusinessRuleException("These members can no longer contact each other");
        }
    }

    /** Anybody else, administrators included, is told that the conversation does not exist. */
    private static Participation asParticipant(Optional<Conversation> conversation, User me) {
        return conversation
                .filter(found -> found.hasParticipant(me.getId()))
                .map(found -> new Participation(found, me))
                .orElseThrow(() -> new ResourceNotFoundException("Conversation not found"));
    }
}
