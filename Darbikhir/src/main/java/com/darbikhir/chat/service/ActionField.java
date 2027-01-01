package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ChatEvent.Field.Kind;

import java.util.Arrays;
import java.util.List;

/**
 * A detail of an action, with the same limits as the request that will run.
 *
 * @param isFixed true when it identifies the action, so the member can read it but not change it
 * @param choices the only values accepted, or empty
 */
record ActionField(String name, Kind kind, boolean isRequired, boolean isFixed, int min, int max, List<String> choices) {

    static ActionField text(String name, int min, int max) {
        return new ActionField(name, Kind.TEXT, true, false, min, max, List.of());
    }

    static ActionField longText(String name, int min, int max) {
        return new ActionField(name, Kind.LONG_TEXT, true, false, min, max, List.of());
    }

    static ActionField number(String name, int min, int max) {
        return new ActionField(name, Kind.NUMBER, true, false, min, max, List.of());
    }

    static ActionField choice(String name, Enum<?>... values) {
        return new ActionField(name, Kind.CHOICE, true, false, 0, 0, Arrays.stream(values).map(Enum::name).toList());
    }

    static ActionField yesOrNo(String name) {
        return new ActionField(name, Kind.CHOICE, true, false, 0, 0, List.of("YES", "NO"));
    }

    static ActionField of(String name, Kind kind) {
        return new ActionField(name, kind, true, false, 0, 0, List.of());
    }

    ActionField optional() {
        return new ActionField(name, kind, false, isFixed, min, max, choices);
    }

    ActionField fixed() {
        return new ActionField(name, kind, false, true, min, max, choices);
    }
}
