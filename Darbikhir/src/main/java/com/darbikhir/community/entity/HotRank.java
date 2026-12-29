package com.darbikhir.community.entity;

import java.time.Instant;

/**
 * Rank of the "hot" order. The first ten votes weigh as much as the next ninety, and a post written
 * 12 hours 30 minutes later weighs as much as ten times more votes. It only changes with a vote, so it is stored.
 */
final class HotRank {

    private static final double SECONDS_PER_POWER_OF_TEN = 45_000;

    private HotRank() {
    }

    static double of(int score, Instant createdAt) {
        return Integer.signum(score) * Math.log10(Math.max(Math.abs(score), 1))
                + createdAt.getEpochSecond() / SECONDS_PER_POWER_OF_TEN;
    }
}
