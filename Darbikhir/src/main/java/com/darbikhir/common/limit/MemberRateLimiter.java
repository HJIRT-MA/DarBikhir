package com.darbikhir.common.limit;

import com.darbikhir.common.exception.TooManyRequestsException;
import com.darbikhir.config.AppProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;

/**
 * Counts the actions of each member over the last hour, in memory.
 * Deleting a post does not give the action back. The counters belong to one instance of the backend
 * and restart from zero with it; several instances would need a shared store.
 */
@Component
public class MemberRateLimiter {

    private static final Logger log = LoggerFactory.getLogger(MemberRateLimiter.class);
    private static final Duration WINDOW = Duration.ofHours(1);

    private final ConcurrentMap<Key, Deque<Instant>> history = new ConcurrentHashMap<>();
    private final AppProperties.Limits limits;
    private final Clock clock;

    @Autowired
    public MemberRateLimiter(AppProperties properties) {
        this(properties, Clock.systemUTC());
    }

    MemberRateLimiter(AppProperties properties, Clock clock) {
        this.limits = properties.getLimits();
        this.clock = clock;
    }

    /** Records the action, or refuses it when the member has reached the limit. */
    public void acquire(UUID userId, MemberAction action) {
        int limit = limitOf(action);
        Instant now = clock.instant();
        // compute() is atomic per key, so simultaneous requests cannot exceed the limit.
        history.compute(new Key(userId, action), (key, previous) -> {
            Deque<Instant> recent = previous == null ? new ArrayDeque<>() : previous;
            dropExpired(recent, now);
            if (recent.size() >= limit) {
                log.warn("SECURITY_AUDIT event=RATE_LIMITED userId={} action={}", userId, action);
                throw new TooManyRequestsException("Too many actions in a short time, try again later");
            }
            recent.addLast(now);
            return recent;
        });
    }

    /** Forgets the members who have been quiet for an hour, so the map does not grow forever. */
    @Scheduled(fixedDelayString = "PT15M", initialDelayString = "PT15M")
    void forgetExpired() {
        Instant now = clock.instant();
        for (Key key : history.keySet()) {
            history.computeIfPresent(key, (ignored, recent) -> {
                dropExpired(recent, now);
                return recent.isEmpty() ? null : recent;
            });
        }
    }

    int trackedMembers() {
        return history.size();
    }

    private static void dropExpired(Deque<Instant> recent, Instant now) {
        while (!recent.isEmpty() && !recent.peekFirst().isAfter(now.minus(WINDOW))) {
            recent.removeFirst();
        }
    }

    private int limitOf(MemberAction action) {
        return switch (action) {
            case POST -> limits.getPostsPerHour();
            case POST_IMAGE -> limits.getPostImagesPerHour();
            case VOTE -> limits.getVotesPerHour();
            case COMMUNITY -> limits.getCommunitiesPerHour();
            case COMMENT -> limits.getCommentsPerHour();
            case REPORT -> limits.getReportsPerHour();
            case CONVERSATION -> limits.getConversationsPerHour();
            case MESSAGE -> limits.getMessagesPerHour();
            case PROPOSAL -> limits.getProposalsPerHour();
            case DOCUMENT -> limits.getDocumentsPerHour();
            case AI_SEARCH -> limits.getAiSearchesPerHour();
            case CHAT -> limits.getChatMessagesPerHour();
            case PLACE_SEARCH -> limits.getPlaceSearchesPerHour();
        };
    }

    private record Key(UUID userId, MemberAction action) {
    }
}
