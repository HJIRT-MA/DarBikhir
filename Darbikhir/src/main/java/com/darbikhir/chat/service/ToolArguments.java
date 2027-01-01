package com.darbikhir.chat.service;

import tools.jackson.databind.JsonNode;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Optional;

/** Reads the arguments written by the model. What is missing, of the wrong type or absurd is ignored. */
record ToolArguments(JsonNode json) {

    private static final BigDecimal MAX_PRICE = new BigDecimal("10000000");
    private static final int MAX_TEXT = 2_000;

    Optional<String> text(String name) {
        JsonNode value = json.path(name);
        if (!value.isString() || value.asString().isBlank() || value.asString().trim().equalsIgnoreCase("null")) {
            return Optional.empty();
        }
        String text = value.asString().trim();
        return Optional.of(text.substring(0, Math.min(MAX_TEXT, text.length())));
    }

    /** A text, a number or yes and no, as the member would have written it. */
    Optional<String> written(String name) {
        JsonNode value = json.path(name);
        if (value.isBoolean()) {
            return Optional.of(value.asBoolean() ? "yes" : "no");
        }
        return value.isNumber() ? Optional.of(value.decimalValue().toPlainString()) : text(name);
    }

    boolean isTrue(String name) {
        return flag(name).orElse(false);
    }

    Optional<Boolean> flag(String name) {
        JsonNode value = json.path(name);
        if (value.isBoolean()) {
            return Optional.of(value.asBoolean());
        }
        return text(name).map(text -> text.toLowerCase(Locale.ROOT))
                .filter(text -> text.equals("true") || text.equals("false")).map(Boolean::valueOf);
    }

    /** Zero means "no limit" for a small model, so it is ignored. */
    Optional<BigDecimal> price(String name) {
        return number(name).filter(value -> value.signum() > 0 && value.compareTo(MAX_PRICE) <= 0);
    }

    Optional<Integer> count(String name, int min, int max) {
        return number(name)
                .filter(value -> value.compareTo(BigDecimal.valueOf(min)) >= 0
                        && value.compareTo(BigDecimal.valueOf(max)) <= 0)
                .map(BigDecimal::intValue);
    }

    Optional<BigDecimal> number(String name) {
        JsonNode value = json.path(name);
        if (value.isNumber()) {
            return Optional.of(value.decimalValue());
        }
        try {
            return text(name).map(text -> new BigDecimal(text.replaceAll("[\\s\\u00A0]", "")));
        } catch (NumberFormatException ex) {
            return Optional.empty();
        }
    }

    <E extends Enum<E>> Optional<E> choice(String name, Class<E> type) {
        return text(name).flatMap(text -> valueOf(text, type));
    }

    <E extends Enum<E>> List<E> choices(String name, Class<E> type) {
        List<E> found = new ArrayList<>();
        for (JsonNode item : json.path(name)) {
            if (item.isString()) {
                valueOf(item.asString(), type).ifPresent(found::add);
            }
        }
        return found;
    }

    private static <E extends Enum<E>> Optional<E> valueOf(String text, Class<E> type) {
        try {
            return Optional.of(Enum.valueOf(type, text.trim().toUpperCase(Locale.ROOT)));
        } catch (IllegalArgumentException ex) {
            return Optional.empty();
        }
    }
}
