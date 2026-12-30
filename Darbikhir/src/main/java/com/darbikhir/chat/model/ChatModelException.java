package com.darbikhir.chat.model;

/** The model did not answer. The message never holds the text of the member. */
public class ChatModelException extends RuntimeException {

    public ChatModelException(String message) {
        super(message);
    }
}
