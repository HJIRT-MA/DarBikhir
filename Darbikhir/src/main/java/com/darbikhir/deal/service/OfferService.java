package com.darbikhir.deal.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.config.AppProperties;
import com.darbikhir.deal.dto.OfferRequest;
import com.darbikhir.deal.dto.OfferResponse;
import com.darbikhir.deal.entity.Offer;
import com.darbikhir.deal.entity.OfferStatus;
import com.darbikhir.deal.repository.OfferRepository;
import com.darbikhir.notification.entity.NotificationType;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.util.UUID;

/** Every change locks the conversation first, so answers are handled one after the other. */
@Service
public class OfferService {

    private static final Logger log = LoggerFactory.getLogger(OfferService.class);

    private final OfferRepository offerRepository;
    private final ConversationAccess access;
    private final MemberRateLimiter rateLimiter;
    private final DealNotifier notifier;
    private final Duration validity;

    public OfferService(
            OfferRepository offerRepository,
            ConversationAccess access,
            MemberRateLimiter rateLimiter,
            DealNotifier notifier,
            AppProperties properties) {
        this.offerRepository = offerRepository;
        this.access = access;
        this.rateLimiter = rateLimiter;
        this.notifier = notifier;
        this.validity = properties.getDeal().getOfferValidity();
    }

    @Transactional
    public OfferResponse propose(UUID conversationId, OfferRequest request, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        access.requireOpenListing(mine);
        offerRepository.expire(conversationId, Instant.now());
        if (offerRepository.existsByPendingKey(conversationId)) {
            throw new ConflictException("An offer is already waiting for an answer");
        }
        OfferResponse created = create(mine, null, request);
        notifier.tellOther(mine, NotificationType.OFFER_RECEIVED);
        return created;
    }

    @Transactional
    public OfferResponse accept(UUID conversationId, UUID offerId, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        Offer offer = requirePending(mine, offerId, false);
        access.requireOpenListing(mine);
        OfferResponse accepted = settle(mine, offer, OfferStatus.ACCEPTED);
        notifier.tellOther(mine, NotificationType.OFFER_ACCEPTED);
        return accepted;
    }

    /** Refusing stays possible after a block. */
    @Transactional
    public OfferResponse refuse(UUID conversationId, UUID offerId, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        OfferResponse refused = settle(mine, requirePending(mine, offerId, false), OfferStatus.REFUSED);
        notifier.tellOther(mine, NotificationType.OFFER_REFUSED);
        return refused;
    }

    @Transactional
    public OfferResponse cancel(UUID conversationId, UUID offerId, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        OfferResponse cancelled = settle(mine, requirePending(mine, offerId, true), OfferStatus.CANCELLED);
        notifier.tellOther(mine, NotificationType.OFFER_CANCELLED);
        return cancelled;
    }

    /** @return the new offer; the previous one stays in the history */
    @Transactional
    public OfferResponse counter(UUID conversationId, UUID offerId, OfferRequest request, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        Offer previous = requirePending(mine, offerId, false);
        access.requireOpenListing(mine);
        settle(mine, previous, OfferStatus.COUNTERED);
        OfferResponse created = create(mine, previous, request);
        notifier.tellOther(mine, NotificationType.OFFER_COUNTERED);
        return created;
    }

    /** Only tidies the table: overdue offers are already treated as expired. */
    @Scheduled(fixedDelayString = "PT1H", initialDelayString = "PT15M")
    @Transactional
    public int expireOverdue() {
        return offerRepository.expire(null, Instant.now());
    }

    private OfferResponse create(Participation mine, Offer previous, OfferRequest request) {
        rateLimiter.acquire(mine.userId(), MemberAction.PROPOSAL);
        Offer offer = offerRepository.saveAndFlush(new Offer(
                mine.conversation(), mine.me(), previous, request.amount(), request.moveInDate(), validity));
        return OfferResponse.from(offer, mine.userId());
    }

    /** Flushes at once, so that the unique pending_key is free for a counter-offer. */
    private OfferResponse settle(Participation mine, Offer offer, OfferStatus outcome) {
        offer.settle(outcome);
        offerRepository.saveAndFlush(offer);
        log.info("SECURITY_AUDIT event=OFFER_SETTLED offerId={} conversationId={} userId={} outcome={}",
                offer.getId(), mine.conversation().getId(), mine.userId(), outcome);
        return OfferResponse.from(offer, mine.userId());
    }

    /** @param byAuthor whether the action belongs to the author of the offer or to its receiver */
    private Offer requirePending(Participation mine, UUID offerId, boolean byAuthor) {
        Offer offer = offerRepository.findByIdAndConversationId(offerId, mine.conversation().getId())
                .orElseThrow(() -> new ResourceNotFoundException("Offer not found"));
        if (offer.isFrom(mine.userId()) != byAuthor) {
            throw new BusinessRuleException(byAuthor
                    ? "Only the author can withdraw an offer"
                    : "Only the receiver can answer an offer");
        }
        if (offer.getEffectiveStatus() != OfferStatus.PENDING) {
            throw new ConflictException("This offer is no longer waiting for an answer");
        }
        return offer;
    }
}
