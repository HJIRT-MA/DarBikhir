package com.darbikhir.common.limit;

/** Actions limited per member, to stop spam. */
public enum MemberAction {
    POST,
    POST_IMAGE,
    COMMENT,
    VOTE,
    /** Creating a community. */
    COMMUNITY,
    REPORT,
    CONVERSATION,
    MESSAGE,
    /** An offer, a counter-offer or a visit. */
    PROPOSAL,
    DOCUMENT,
    /** A question to DarAI. */
    CHAT,
    /** Suggestions while a place is typed: several per search. */
    PLACE_SEARCH
}
