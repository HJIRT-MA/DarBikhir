package com.darbikhir.community.dto;

/** @param myVote 1, -1, or 0 when the member has no vote. */
public record VoteResponse(int score, int myVote) {
}
