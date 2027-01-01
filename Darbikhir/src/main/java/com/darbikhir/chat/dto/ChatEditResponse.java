package com.darbikhir.chat.dto;

import java.util.Map;

/**
 * @param confirmation the new card, which replaces the old one; null when a value is refused
 * @param problems     why each refused value is not valid, by name of field
 */
public record ChatEditResponse(ChatEvent.Confirmation confirmation, Map<String, String> problems) {
}
