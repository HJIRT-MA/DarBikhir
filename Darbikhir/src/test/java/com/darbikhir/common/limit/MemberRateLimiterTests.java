package com.darbikhir.common.limit;

import com.darbikhir.common.exception.TooManyRequestsException;
import com.darbikhir.config.AppProperties;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class MemberRateLimiterTests {

    private final MovingClock clock = new MovingClock();
    private final UUID member = UUID.randomUUID();
    private final MemberRateLimiter limiter = new MemberRateLimiter(limits(2), clock);

    @Test
    void limitIsPerMemberAndPerAction() {
        limiter.acquire(member, MemberAction.POST);
        limiter.acquire(member, MemberAction.POST);
        assertThatThrownBy(() -> limiter.acquire(member, MemberAction.POST))
                .isInstanceOf(TooManyRequestsException.class);

        limiter.acquire(member, MemberAction.COMMENT);
        limiter.acquire(UUID.randomUUID(), MemberAction.POST);
    }

    @Test
    void windowSlidesOverOneHour() {
        limiter.acquire(member, MemberAction.POST);
        clock.advance(Duration.ofMinutes(40));
        limiter.acquire(member, MemberAction.POST);
        clock.advance(Duration.ofMinutes(20));

        // The first action is one hour old, the second one still counts.
        limiter.acquire(member, MemberAction.POST);
        assertThatThrownBy(() -> limiter.acquire(member, MemberAction.POST))
                .isInstanceOf(TooManyRequestsException.class);
    }

    @Test
    void quietMembersAreForgotten() {
        limiter.acquire(member, MemberAction.POST);
        limiter.forgetExpired();
        assertThat(limiter.trackedMembers()).isEqualTo(1);

        clock.advance(Duration.ofHours(1));
        limiter.forgetExpired();
        assertThat(limiter.trackedMembers()).isZero();
    }

    private static AppProperties limits(int postsPerHour) {
        AppProperties properties = new AppProperties();
        properties.getLimits().setPostsPerHour(postsPerHour);
        return properties;
    }

    private static class MovingClock extends Clock {
        private Instant now = Instant.parse("2027-01-18T10:00:00Z");

        void advance(Duration duration) {
            now = now.plus(duration);
        }

        @Override
        public Instant instant() {
            return now;
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return this;
        }
    }
}
