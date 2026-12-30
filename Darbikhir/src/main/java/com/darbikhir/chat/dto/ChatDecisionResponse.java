package com.darbikhir.chat.dto;

import java.util.UUID;

/** @param dealConversationId conversation with the owner, only after a message was sent */
public record ChatDecisionResponse(boolean accepted, UUID dealConversationId) {
}
