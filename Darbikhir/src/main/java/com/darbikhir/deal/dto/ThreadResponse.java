package com.darbikhir.deal.dto;

import java.util.List;

/** Everything an open conversation shows. Messages are oldest first. */
public record ThreadResponse(
        ConversationResponse conversation,
        List<MessageResponse> messages,
        boolean hasOlder
) {
}
