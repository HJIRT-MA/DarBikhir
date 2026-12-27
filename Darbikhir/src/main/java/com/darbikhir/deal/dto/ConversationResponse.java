package com.darbikhir.deal.dto;

import com.darbikhir.deal.entity.Conversation;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.entity.RentalType;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * A conversation as one of its participants sees it.
 *
 * @param listingTitle null for the seeker when a moderator hid the listing
 * @param otherName    null when the other participant is suspended
 * @param canWrite     false after a block, a suspension, or when a moderator hid the listing
 * @param canPropose   false as well when the listing is not published any more
 * @param hasNews      true when a message, an offer, a visit or an answer was not seen yet
 */
public record ConversationResponse(
        UUID id,
        UUID listingId,
        String listingTitle,
        BigDecimal listingPrice,
        RentalType rentalType,
        boolean owner,
        String otherName,
        boolean blockedByMe,
        boolean canWrite,
        boolean canPropose,
        MessageResponse lastMessage,
        long unreadCount,
        boolean hasNews,
        int lastNumber,
        Instant lastActivityAt
) {
    public static ConversationResponse from(
            Conversation conversation,
            UUID viewerId,
            boolean blockedByMe,
            boolean blocked,
            MessageResponse lastMessage,
            long unreadCount,
            boolean hasNews) {
        Listing listing = conversation.getListing();
        User other = conversation.otherThan(viewerId);
        boolean owner = !conversation.isSeeker(viewerId);
        boolean titleVisible = owner || !listing.isHidden();
        boolean canWrite = !blocked && conversation.isOpenTo(viewerId);
        return new ConversationResponse(
                conversation.getId(),
                listing.getId(),
                titleVisible ? listing.getTitle() : null,
                titleVisible ? listing.getPrice() : null,
                listing.getRentalType(),
                owner,
                other.getStatus() == UserStatus.ACTIVE ? other.getFullName() : null,
                blockedByMe,
                canWrite,
                canWrite && listing.isPublished(),
                lastMessage,
                unreadCount,
                hasNews,
                conversation.getLastNumber(),
                conversation.getLastActivityAt());
    }
}
