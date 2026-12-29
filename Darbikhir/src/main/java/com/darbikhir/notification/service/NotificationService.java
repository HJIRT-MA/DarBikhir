package com.darbikhir.notification.service;

import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.notification.dto.NotificationResponse;
import com.darbikhir.notification.dto.UnreadCountResponse;
import com.darbikhir.notification.entity.Notification;
import com.darbikhir.notification.entity.NotificationType;
import com.darbikhir.notification.repository.NotificationRepository;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
public class NotificationService {

    private final NotificationRepository notificationRepository;
    private final UserService userService;

    public NotificationService(NotificationRepository notificationRepository, UserService userService) {
        this.notificationRepository = notificationRepository;
        this.userService = userService;
    }

    // --- For the recipient ---

    @Transactional
    public PageResponse<NotificationResponse> list(int page, int size, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return PageResponse.from(
                notificationRepository.findMine(userId, PageRequest.of(page, size)), NotificationResponse::from);
    }

    @Transactional
    public UnreadCountResponse countUnread(Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return new UnreadCountResponse(notificationRepository.countByRecipientIdAndReadAtIsNull(userId));
    }

    @Transactional
    public void markRead(UUID notificationId, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        if (!notificationRepository.existsByIdAndRecipientId(notificationId, userId)) {
            throw new ResourceNotFoundException("Notification not found");
        }
        notificationRepository.markRead(notificationId, Instant.now());
    }

    @Transactional
    public void markAllRead(Jwt jwt) {
        notificationRepository.markAllRead(userService.requireActiveUser(jwt).getId(), Instant.now());
    }

    // --- For the other services: saved with the event itself, or not at all ---

    /** Several unread messages of a conversation give one notification. The conversation must be locked. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void notifyMessage(User recipient, User sender, UUID conversationId, Listing listing) {
        if (notificationRepository.refreshNewMessage(recipient.getId(), conversationId, Instant.now()) == 0) {
            notifyInConversation(NotificationType.NEW_MESSAGE, recipient, sender, conversationId, listing);
        }
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void notifyInConversation(
            NotificationType type, User recipient, User actor, UUID conversationId, Listing listing) {
        notificationRepository.save(Notification.inConversation(type, recipient, actor, conversationId, listing));
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void notifyAboutPost(NotificationType type, User author, UUID postId) {
        notificationRepository.save(Notification.aboutPost(type, author, postId));
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void notifyReply(NotificationType type, User recipient, User actor, UUID postId) {
        notificationRepository.save(Notification.aboutReply(type, recipient, actor, postId));
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void notifyAboutAccount(NotificationType type, User member) {
        notificationRepository.save(Notification.aboutAccount(type, member));
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void notifyAboutListing(NotificationType type, Listing listing) {
        notificationRepository.save(Notification.aboutListing(type, listing));
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void markConversationRead(UUID userId, UUID conversationId) {
        notificationRepository.markConversationRead(userId, conversationId, Instant.now());
    }
}
