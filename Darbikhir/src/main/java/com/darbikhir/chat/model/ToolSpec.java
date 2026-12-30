package com.darbikhir.chat.model;

import tools.jackson.databind.JsonNode;

/** @param parameters JSON schema of the arguments */
public record ToolSpec(String name, String description, JsonNode parameters) {
}
