package com.darbikhir.chat.model;

import java.util.List;

/** @param toolName only for the result of a tool */
public record ModelMessage(Role role, String text, List<ToolCall> toolCalls, String toolName) {

    public enum Role {
        SYSTEM,
        USER,
        ASSISTANT,
        TOOL
    }

    public static ModelMessage system(String text) {
        return new ModelMessage(Role.SYSTEM, text, List.of(), null);
    }

    public static ModelMessage user(String text) {
        return new ModelMessage(Role.USER, text, List.of(), null);
    }

    public static ModelMessage assistant(ModelReply reply) {
        return new ModelMessage(Role.ASSISTANT, reply.text(), List.copyOf(reply.toolCalls()), null);
    }

    public static ModelMessage toolResult(String toolName, String result) {
        return new ModelMessage(Role.TOOL, result, List.of(), toolName);
    }

    public int length() {
        return text.length() + toolCalls.stream().mapToInt(call -> call.arguments().toString().length()).sum();
    }
}
