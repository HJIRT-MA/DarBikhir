package com.darbikhir.deal.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.deal.dto.VisitRequest;
import com.darbikhir.deal.dto.VisitResponse;
import com.darbikhir.deal.entity.Visit;
import com.darbikhir.deal.entity.VisitStatus;
import com.darbikhir.deal.repository.VisitRepository;
import com.darbikhir.notification.entity.NotificationType;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.util.UUID;

@Service
public class VisitService {

    private static final Duration FURTHEST = Duration.ofDays(365);

    private final VisitRepository visitRepository;
    private final ConversationAccess access;
    private final MemberRateLimiter rateLimiter;
    private final DealNotifier notifier;

    public VisitService(
            VisitRepository visitRepository,
            ConversationAccess access,
            MemberRateLimiter rateLimiter,
            DealNotifier notifier) {
        this.visitRepository = visitRepository;
        this.access = access;
        this.rateLimiter = rateLimiter;
        this.notifier = notifier;
    }

    @Transactional
    public VisitResponse propose(UUID conversationId, VisitRequest request, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        access.requireOpenListing(mine);
        if (request.scheduledAt().isAfter(Instant.now().plus(FURTHEST))) {
            throw new BusinessRuleException("A visit cannot be planned more than one year ahead");
        }
        rateLimiter.acquire(mine.userId(), MemberAction.PROPOSAL);
        return saved(new Visit(mine.conversation(), mine.me(), request.scheduledAt()), mine,
                NotificationType.VISIT_PROPOSED);
    }

    @Transactional
    public VisitResponse confirm(UUID conversationId, UUID visitId, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        Visit visit = requireVisit(mine, visitId);
        if (visit.isFrom(mine.userId())) {
            throw new BusinessRuleException("The other participant has to confirm the visit");
        }
        if (visit.getStatus() != VisitStatus.PROPOSED) {
            throw new ConflictException("This visit is no longer waiting for an answer");
        }
        requireNotPast(visit);
        access.requireOpenListing(mine);
        visit.confirm();
        return saved(visit, mine, NotificationType.VISIT_CONFIRMED);
    }

    /** Both participants can cancel, even after a block. */
    @Transactional
    public VisitResponse cancel(UUID conversationId, UUID visitId, Jwt jwt) {
        Participation mine = access.lock(conversationId, jwt);
        Visit visit = requireVisit(mine, visitId);
        if (visit.getStatus() == VisitStatus.CANCELLED) {
            throw new ConflictException("This visit is already cancelled");
        }
        requireNotPast(visit);
        visit.cancel();
        return saved(visit, mine, NotificationType.VISIT_CANCELLED);
    }

    private VisitResponse saved(Visit visit, Participation mine, NotificationType event) {
        visitRepository.saveAndFlush(visit);
        notifier.tellOther(mine, event);
        return VisitResponse.from(visit, mine.userId());
    }

    private Visit requireVisit(Participation mine, UUID visitId) {
        return visitRepository.findByIdAndConversationId(visitId, mine.conversation().getId())
                .orElseThrow(() -> new ResourceNotFoundException("Visit not found"));
    }

    private static void requireNotPast(Visit visit) {
        if (visit.isPast()) {
            throw new BusinessRuleException("The date of this visit has passed");
        }
    }
}
