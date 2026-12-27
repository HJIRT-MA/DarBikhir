package com.darbikhir.deal.service;

import com.darbikhir.deal.entity.Conversation;
import com.darbikhir.user.entity.User;

import java.util.UUID;

/** A member inside one of their conversations. */
record Participation(Conversation conversation, User me) {

    UUID userId() {
        return me.getId();
    }

    User other() {
        return conversation.otherThan(me.getId());
    }
}
