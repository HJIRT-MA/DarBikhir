package com.darbikhir.notification.dto;

import com.darbikhir.listing.entity.Listing;
import com.darbikhir.notification.entity.Notification;
import com.darbikhir.notification.entity.NotificationType;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;

import java.time.Instant;
import java.util.UUID;

/**
 * The app writes the sentence from the type and the names.
 *
 * @param actorName    null for a decision of the moderators, or when the member is suspended
 * @param listingTitle null when a moderator hid the listing of somebody else
 */
public record NotificationResponse(
        UUID id,
        NotificationType type,
        String actorName,
        String listingTitle,
        UUID conversationId,
        UUID listingId,
        UUID postId,
        boolean read,
        Instant createdAt
) {
    public static NotificationResponse from(Notification notification) {
        User actor = notification.getActor();
        Listing listing = notification.getListing();
        boolean titleVisible = listing != null
                && (!listing.isHidden() || listing.isOwnedBy(notification.getRecipient().getId()));
        return new NotificationResponse(
                notification.getId(),
                notification.getType(),
                actor != null && actor.getStatus() == UserStatus.ACTIVE ? actor.getFullName() : null,
                titleVisible ? listing.getTitle() : null,
                notification.getConversationId(),
                listing == null ? null : listing.getId(),
                notification.getPostId(),
                notification.isRead(),
                notification.getCreatedAt());
    }
}
