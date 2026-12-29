package com.darbikhir.common.limit;

/** Actions limited per member, to stop spam. */
public enum MemberAction {
    POST,
    COMMENT,
    REPORT,
    CONVERSATION,
    MESSAGE,
    /** An offer, a counter-offer or a visit. */
    PROPOSAL,
    DOCUMENT,
    AI_SEARCH,
    /** Suggestions while a place is typed: several per search. */
    PLACE_SEARCH
}
