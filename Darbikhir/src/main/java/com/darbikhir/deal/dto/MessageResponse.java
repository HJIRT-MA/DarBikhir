package com.darbikhir.deal.dto;

import com.darbikhir.deal.entity.Message;
import com.darbikhir.user.entity.UserStatus;

import java.time.Instant;
import java.util.UUID;

/** @param body null when the sender is suspended */
public record MessageResponse(UUID id, int number, boolean mine, String body, Instant createdAt) {

    public static MessageResponse from(Message message, UUID viewerId) {
        return new MessageResponse(
                message.getId(),
                message.getEntryNumber(),
                message.getSender().getId().equals(viewerId),
                message.getSender().getStatus() == UserStatus.ACTIVE ? message.getBody() : null,
                message.getCreatedAt());
    }
}
