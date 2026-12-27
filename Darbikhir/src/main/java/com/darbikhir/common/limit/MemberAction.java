package com.darbikhir.common.limit;

/** Actions limited per member, to stop spam. */
public enum MemberAction {
    POST,
    COMMENT,
    REPORT,
    CONVERSATION,
    MESSAGE
}
