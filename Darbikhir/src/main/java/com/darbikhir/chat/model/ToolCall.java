package com.darbikhir.chat.model;

import tools.jackson.databind.JsonNode;

/** @param arguments written by the model, so never trusted */
public record ToolCall(String name, JsonNode arguments) {
}
