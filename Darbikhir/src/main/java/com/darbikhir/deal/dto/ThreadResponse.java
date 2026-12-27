package com.darbikhir.deal.dto;

import java.util.List;

/** Everything an open conversation shows. Entries are oldest first; offers and visits are always complete, because their state changes. */
public record ThreadResponse(
        ConversationResponse conversation,
        List<MessageResponse> messages,
        boolean hasOlder,
        List<OfferResponse> offers,
        List<VisitResponse> visits
) {
}
