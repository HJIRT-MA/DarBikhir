package com.darbikhir.chat.model;

import java.util.List;

public record ModelReply(String text, List<ToolCall> toolCalls) {
}
