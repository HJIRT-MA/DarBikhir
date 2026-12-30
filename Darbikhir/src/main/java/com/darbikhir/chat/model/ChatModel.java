package com.darbikhir.chat.model;

import java.util.List;
import java.util.function.Consumer;

/** A language model able to call tools. The rest of the chat does not know which provider answers. */
public interface ChatModel {

    boolean isConfigured();

    /**
     * Continues the conversation until the model stops or asks for tools.
     *
     * @param onText receives the text while it is written; an exception thrown here stops the model
     * @throws ChatModelException when the model is unreachable, too slow or unreadable
     */
    ModelReply reply(List<ModelMessage> messages, List<ToolSpec> tools, Consumer<String> onText);
}
