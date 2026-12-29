package com.darbikhir.moderation.service;

import com.darbikhir.community.entity.Comment;
import com.darbikhir.community.entity.Post;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.moderation.entity.Report;
import com.darbikhir.notification.entity.NotificationType;
import com.darbikhir.notification.service.NotificationService;
import org.springframework.stereotype.Component;

/** Tells authors that their content was hidden or restored, without naming the moderator. */
@Component
class ModerationNotifier {

    private final NotificationService notificationService;

    ModerationNotifier(NotificationService notificationService) {
        this.notificationService = notificationService;
    }

    void targetHidden(Report report) {
        switch (report.getTargetType()) {
            case POST -> hidden(report.getPost());
            case COMMENT -> hidden(report.getComment());
            case LISTING -> notificationService.notifyAboutListing(
                    NotificationType.LISTING_HIDDEN, report.getListing());
        }
    }

    void hidden(Post post) {
        notificationService.notifyAboutPost(NotificationType.POST_HIDDEN, post.getAuthor(), post.getId());
    }

    void hidden(Comment comment) {
        notificationService.notifyAboutPost(
                NotificationType.COMMENT_HIDDEN, comment.getAuthor(), comment.getPost().getId());
    }

    void restored(Post post) {
        notificationService.notifyAboutPost(NotificationType.POST_RESTORED, post.getAuthor(), post.getId());
    }

    void restored(Comment comment) {
        notificationService.notifyAboutPost(
                NotificationType.COMMENT_RESTORED, comment.getAuthor(), comment.getPost().getId());
    }

    void restored(Listing listing) {
        notificationService.notifyAboutListing(NotificationType.LISTING_RESTORED, listing);
    }
}
