package com.darbikhir.deal.service;

import com.darbikhir.deal.entity.Conversation;
import com.darbikhir.notification.entity.NotificationType;
import com.darbikhir.notification.service.NotificationService;
import org.springframework.stereotype.Component;

/** Tells the other participant what the caller has just done. */
@Component
class DealNotifier {

    private final NotificationService notificationService;

    DealNotifier(NotificationService notificationService) {
        this.notificationService = notificationService;
    }

    void messageSent(Participation mine) {
        Conversation conversation = mine.conversation();
        notificationService.notifyMessage(
                mine.other(), mine.me(), conversation.getId(), conversation.getListing());
    }

    void tellOther(Participation mine, NotificationType type) {
        Conversation conversation = mine.conversation();
        notificationService.notifyInConversation(
                type, mine.other(), mine.me(), conversation.getId(), conversation.getListing());
    }
}
