package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ActionType;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;

/**
 * An action being prepared. It is immutable: the card of the member and what runs are the same object.
 *
 * @param target what the action is about, or null as long as it is not known
 * @param values the details already known, checked, by name of field
 * @param next   the action that waits for this one, or null
 */
record ActionDraft(ActionType type, ActionTarget target, Map<String, String> values, ActionDraft next) {

    ActionDraft {
        values = Map.copyOf(values);
    }

    static ActionDraft of(ActionType type) {
        return new ActionDraft(type, null, Map.of(), null);
    }

    ActionDraft about(ActionTarget chosen) {
        return new ActionDraft(type, chosen, values, next);
    }

    ActionDraft before(ActionDraft waiting) {
        return new ActionDraft(type, target, values, waiting);
    }

    ActionDraft with(String field, String value) {
        Map<String, String> changed = new LinkedHashMap<>(values);
        if (value == null || value.isBlank()) {
            changed.remove(field);
        } else {
            changed.put(field, value);
        }
        return new ActionDraft(type, target, changed, next);
    }

    /** What the member gave is never replaced by a proposed value. */
    ActionDraft withDefault(String field, String value) {
        return has(field) ? this : with(field, value);
    }

    boolean has(String field) {
        return values.containsKey(field);
    }

    /** @return the value, or null */
    String get(String field) {
        return values.get(field);
    }

    Optional<String> find(String field) {
        return Optional.ofNullable(values.get(field));
    }
}
