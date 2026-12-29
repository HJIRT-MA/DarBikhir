package com.darbikhir.community.repository;

/** What a member wrote and what others think of it. Only visible contents count. */
public interface ContributionTotals {

    long getTotal();

    long getScore();
}
