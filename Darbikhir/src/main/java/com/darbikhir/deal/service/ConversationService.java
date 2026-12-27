package com.darbikhir.deal.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.deal.dto.ConversationReceipt;
import com.darbikhir.deal.dto.ConversationRequest;
import com.darbikhir.deal.dto.ConversationResponse;
import com.darbikhir.deal.dto.MessagePage;
import com.darbikhir.deal.dto.MessageRequest;
import com.darbikhir.deal.dto.MessageResponse;
import com.darbikhir.deal.dto.OfferResponse;
import com.darbikhir.deal.dto.ThreadResponse;
import com.darbikhir.deal.dto.VisitResponse;
import com.darbikhir.deal.entity.ContactBlock;
import com.darbikhir.deal.entity.Conversation;
import com.darbikhir.deal.entity.Message;
import com.darbikhir.deal.repository.ContactBlockRepository;
import com.darbikhir.deal.repository.ConversationRepository;
import com.darbikhir.deal.repository.MessageRepository;
import com.darbikhir.deal.repository.OfferRepository;
import com.darbikhir.deal.repository.VisitRepository;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.notification.repository.NotificationRepository;
import com.darbikhir.notification.service.NotificationService;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.Limit;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
public class ConversationService {

    static final int MESSAGES_PER_PAGE = 50;

    private static final Logger log = LoggerFactory.getLogger(ConversationService.class);

    private final ConversationRepository conversationRepository;
    private final MessageRepository messageRepository;
    private final OfferRepository offerRepository;
    private final VisitRepository visitRepository;
    private final ContactBlockRepository blockRepository;
    private final ListingRepository listingRepository;
    private final ConversationAccess access;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;
    private final DealNotifier notifier;
    private final NotificationService notificationService;
    private final NotificationRepository notificationRepository;

    public ConversationService(
            ConversationRepository conversationRepository,
            MessageRepository messageRepository,
            OfferRepository offerRepository,
            VisitRepository visitRepository,
            ContactBlockRepository blockRepository,
            ListingRepository listingRepository,
            ConversationAccess access,
            UserService userService,
            MemberRateLimiter rateLimiter,
            DealNotifier notifier,
            NotificationService notificationService,
            NotificationRepository notificationRepository) {
        this.conversationRepository = conversationRepository;
        this.messageRepository = messageRepository;
        this.offerRepository = offerRepository;
        this.visitRepository = visitRepository;
        this.blockRepository = blockRepository;
        this.listingRepository = listingRepository;
        this.access = access;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
        this.notifier = notifier;
        this.notificationService = notificationService;
        this.notificationRepository = notificationRepository;
    }

    // --- Reading ---

    @Transactional
    public PageResponse<ConversationResponse> list(UUID listingId, int page, int size, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        Page<Conversation> conversations =
                conversationRepository.findMine(userId, listingId, PageRequest.of(page, size));
        Map<UUID, ConversationResponse> responses = describe(conversations.getContent(), userId);
        return PageResponse.from(conversations, conversation -> responses.get(conversation.getId()));
    }

    /** @param after number of the last entry the app already has, or null for the latest messages */
    @Transactional
    public ThreadResponse thread(UUID conversationId, Integer after, Jwt jwt) {
        Participation mine = access.read(conversationId, jwt);
        UUID userId = mine.userId();
        MessagePage page = after == null
                ? messagesBefore(conversationId, Integer.MAX_VALUE, userId)
                : new MessagePage(messageRepository.findAfter(conversationId, after, Limit.of(MESSAGES_PER_PAGE))
                        .stream().map(message -> MessageResponse.from(message, userId)).toList(), false);
        return new ThreadResponse(
                describe(List.of(mine.conversation()), userId).get(conversationId),
                page.messages(),
                page.hasOlder(),
                offerRepository.findByConversationIdOrderByEntryNumber(conversationId).stream()
                        .map(offer -> OfferResponse.from(offer, userId)).toList(),
                visitRepository.findByConversationIdOrderByEntryNumber(conversationId).stream()
                        .map(visit -> VisitResponse.from(visit, userId)).toList());
    }

    @Transactional
    public MessagePage olderMessages(UUID conversationId, int before, Jwt jwt) {
        return messagesBefore(conversationId, before, access.read(conversationId, jwt).userId());
    }

    // --- Writing ---

    /** Opens the conversation about a listing, or continues it, with a message. */
    @Transactional
    public ConversationReceipt contact(ConversationRequest request, Jwt jwt) {
        User seeker = userService.requireActiveUser(jwt);
        Listing listing = listingRepository.findWithOwnerById(request.listingId())
                .filter(found -> found.isVisibleTo(seeker.getId()))
                .orElseThrow(() -> new ResourceNotFoundException("Listing not found"));
        if (listing.isOwnedBy(seeker.getId())) {
            throw new BusinessRuleException("Members cannot contact themselves");
        }
        access.requireNoBlock(seeker, listing.getOwner());

        int created = conversationRepository.insertIfAbsent(
                UUID.randomUUID(), listing.getId(), seeker.getId(), listing.getOwner().getId(), Instant.now());
        if (created == 1) {
            rateLimiter.acquire(seeker.getId(), MemberAction.CONVERSATION);
        }
        Conversation conversation = conversationRepository.findLocked(listing.getId(), seeker.getId())
                .orElseThrow(() -> new IllegalStateException("Conversation could not be created"));
        write(new Participation(conversation, seeker), request.message());
        return new ConversationReceipt(conversation.getId());
    }

    @Transactional
    public MessageResponse send(UUID conversationId, MessageRequest request, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        access.requireOpen(mine);
        return MessageResponse.from(write(mine, request.body()), mine.userId());
    }

    @Transactional
    public void markRead(UUID conversationId, int number, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        mine.conversation().markRead(mine.userId(), number);
        // Otherwise something arrived that the member has not seen yet.
        if (number >= mine.conversation().getLastNumber()) {
            notificationService.markConversationRead(mine.userId(), conversationId);
        }
    }

    // --- Blocking ---

    @Transactional
    public void block(UUID conversationId, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        UUID otherId = mine.other().getId();
        if (blockRepository.insertIfAbsent(mine.userId(), otherId, Instant.now()) == 1) {
            log.info("SECURITY_AUDIT event=CONTACT_BLOCKED userId={} blockedId={}", mine.userId(), otherId);
        }
    }

    @Transactional
    public void unblock(UUID conversationId, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        UUID otherId = mine.other().getId();
        if (blockRepository.remove(mine.userId(), otherId) == 1) {
            log.info("SECURITY_AUDIT event=CONTACT_UNBLOCKED userId={} blockedId={}", mine.userId(), otherId);
        }
    }

    // --- Helpers ---

    private Message write(Participation mine, String body) {
        rateLimiter.acquire(mine.userId(), MemberAction.MESSAGE);
        Message message = messageRepository.saveAndFlush(new Message(mine.conversation(), mine.me(), body.trim()));
        notifier.messageSent(mine);
        return message;
    }

    private MessagePage messagesBefore(UUID conversationId, int before, UUID userId) {
        List<Message> latestFirst =
                messageRepository.findBefore(conversationId, before, Limit.of(MESSAGES_PER_PAGE + 1));
        boolean hasOlder = latestFirst.size() > MESSAGES_PER_PAGE;
        List<MessageResponse> messages = latestFirst.stream()
                .limit(MESSAGES_PER_PAGE)
                .map(message -> MessageResponse.from(message, userId))
                .toList();
        return new MessagePage(messages.reversed(), hasOlder);
    }

    /** The number of queries does not depend on the number of conversations. */
    private Map<UUID, ConversationResponse> describe(List<Conversation> conversations, UUID userId) {
        if (conversations.isEmpty()) {
            return Map.of();
        }
        List<UUID> ids = conversations.stream().map(Conversation::getId).toList();
        List<UUID> otherIds = conversations.stream()
                .map(conversation -> conversation.otherThan(userId).getId()).distinct().toList();
        List<ContactBlock> blocks = blockRepository.findBetween(userId, otherIds);
        Map<UUID, Message> latest = messageRepository.findLatest(ids).stream()
                .collect(Collectors.toMap(message -> message.getConversation().getId(), Function.identity()));
        Map<UUID, Long> unread = messageRepository.countUnread(ids, userId).stream()
                .collect(Collectors.toMap(
                        MessageRepository.UnreadCount::getConversationId, MessageRepository.UnreadCount::getTotal));

        Set<UUID> withNews = notificationRepository.findConversationsWithNews(userId, ids);

        return conversations.stream().collect(Collectors.toMap(Conversation::getId, conversation -> {
            UUID otherId = conversation.otherThan(userId).getId();
            boolean blockedByMe = blocks.stream().anyMatch(block -> block.getBlockedId().equals(otherId));
            boolean blockedByOther = blocks.stream().anyMatch(block -> block.getBlockerId().equals(otherId));
            Message last = latest.get(conversation.getId());
            return ConversationResponse.from(
                    conversation, userId, blockedByMe, blockedByMe || blockedByOther,
                    last == null ? null : MessageResponse.from(last, userId),
                    unread.getOrDefault(conversation.getId(), 0L),
                    withNews.contains(conversation.getId()));
        }));
    }
}
