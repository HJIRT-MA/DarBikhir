package com.darbikhir.deal.dto;

import java.util.List;

/** Oldest first. */
public record MessagePage(List<MessageResponse> messages, boolean hasOlder) {
}
