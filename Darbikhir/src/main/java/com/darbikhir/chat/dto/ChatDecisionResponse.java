package com.darbikhir.chat.dto;

import java.util.List;
import java.util.UUID;

/**
 * What really happened, in the language of the conversation.
 *
 * @param openLabel      button that opens the result, or null
 * @param route          screen of the result, or null
 * @param draftListingId a listing that still needs its photos before it is published, or null
 * @param draftText      what to say as long as this listing is not published
 * @param next           what follows: the next question or card of an action that waited for this one
 */
public record ChatDecisionResponse(
        boolean accepted, String text, String openLabel, String route, UUID draftListingId, String draftText,
        List<Next> next) {

    /** Same names and contents as the events of an answer. */
    public record Next(String name, ChatEvent data) {
    }
}
