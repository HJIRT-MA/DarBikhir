package com.darbikhir.community.dto;

import java.time.Duration;
import java.time.Instant;

/** Age of the posts in the TOP order; the other orders ignore it. */
public enum TopPeriod {
    DAY(Duration.ofDays(1)),
    WEEK(Duration.ofDays(7)),
    MONTH(Duration.ofDays(30)),
    ALL(null);

    private final Duration length;

    TopPeriod(Duration length) {
        this.length = length;
    }

    /** @return null when there is no limit */
    public Instant start() {
        return length == null ? null : Instant.now().minus(length);
    }
}
