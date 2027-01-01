package com.darbikhir.chat.service;

import com.darbikhir.chat.dto.ActionType;
import com.darbikhir.chat.dto.ChatEvent.Field.Kind;
import com.darbikhir.community.entity.CommunityKind;
import com.darbikhir.community.entity.PostTag;
import com.darbikhir.crm.entity.ProspectStage;
import com.darbikhir.listing.entity.PropertyType;
import com.darbikhir.listing.entity.RentalType;
import com.darbikhir.moderation.entity.ReportReason;
import com.darbikhir.security.AppRole;

import java.util.Arrays;
import java.util.List;
import java.util.Optional;

import static com.darbikhir.chat.service.ActionField.choice;
import static com.darbikhir.chat.service.ActionField.longText;
import static com.darbikhir.chat.service.ActionField.number;
import static com.darbikhir.chat.service.ActionField.text;
import static com.darbikhir.chat.service.ActionField.yesOrNo;

/**
 * What an action needs. The controllers check the roles, and DarAI calls the services directly: the role is
 * therefore checked here too.
 *
 * @param role null for every member
 */
record ActionSpec(ActionTarget.Kind target, AppRole role, List<ActionField> fields) {

    static ActionSpec of(ActionType type) {
        return switch (type) {
            case CREATE_COMMUNITY -> on(ActionTarget.Kind.NONE,
                    text("name", 3, 60),
                    choice("kind", CommunityKind.values()),
                    longText("description", 10, 255),
                    longText("rules", 1, 2000).optional());
            case EDIT_COMMUNITY -> on(ActionTarget.Kind.MODERATED_COMMUNITY,
                    longText("description", 10, 255),
                    longText("rules", 1, 2000).optional());
            case JOIN_COMMUNITY -> on(ActionTarget.Kind.COMMUNITY);
            case LEAVE_COMMUNITY -> on(ActionTarget.Kind.JOINED_COMMUNITY);
            case WRITE_POST -> on(ActionTarget.Kind.JOINED_COMMUNITY,
                    longText("body", 1, 5000),
                    text("title", 5, 180),
                    choice("tag", PostTag.values()).optional());
            case EDIT_POST -> on(ActionTarget.Kind.MY_POST, text("title", 5, 180), longText("body", 1, 5000));
            case DELETE_POST -> on(ActionTarget.Kind.MY_POST);
            case COMMENT_POST -> on(ActionTarget.Kind.POST, longText("body", 1, 2000));
            case SAVE_POST, UPVOTE_POST, DOWNVOTE_POST -> on(ActionTarget.Kind.POST);
            case UNSAVE_POST -> on(ActionTarget.Kind.SAVED_POST);
            case REPORT_POST -> on(ActionTarget.Kind.POST, report());
            case SAVE_FAVORITE -> on(ActionTarget.Kind.LISTING);
            case REMOVE_FAVORITE -> on(ActionTarget.Kind.FAVORITE);
            case CONTACT_OWNER -> on(ActionTarget.Kind.LISTING, longText("message", 1, 2000));
            case REPORT_LISTING -> on(ActionTarget.Kind.LISTING, report());
            case PUBLISH_LISTING -> new ActionSpec(ActionTarget.Kind.NONE, AppRole.OWNER, List.of(
                    choice("propertyType", PropertyType.values()),
                    ActionField.of("place", Kind.PLACE),
                    number("price", 1, 9_999_999),
                    number("bedrooms", 0, 50),
                    number("area", 1, 10_000),
                    number("bathrooms", 0, 50),
                    yesOrNo("furnished"),
                    choice("rentalType", RentalType.values()),
                    text("title", 5, 180),
                    longText("description", 10, 5000),
                    ActionField.of("availableFrom", Kind.DATE).optional()));
            case EDIT_LISTING -> new ActionSpec(ActionTarget.Kind.MY_LISTING, AppRole.OWNER, List.of(
                    text("title", 5, 180),
                    longText("description", 10, 5000),
                    number("price", 1, 9_999_999),
                    number("bedrooms", 0, 50),
                    number("bathrooms", 0, 50),
                    number("area", 1, 10_000),
                    yesOrNo("furnished"),
                    ActionField.of("availableFrom", Kind.DATE).optional()));
            case PUBLISH_DRAFT, ARCHIVE_LISTING ->
                    new ActionSpec(ActionTarget.Kind.MY_LISTING, AppRole.OWNER, List.of());
            case REPLY -> on(ActionTarget.Kind.CONVERSATION, longText("message", 1, 2000));
            case MAKE_OFFER, COUNTER_OFFER -> on(ActionTarget.Kind.CONVERSATION,
                    number("amount", 1, 9_999_999), ActionField.of("moveInDate", Kind.DATE).optional());
            case ACCEPT_OFFER, REFUSE_OFFER, CANCEL_OFFER -> on(ActionTarget.Kind.CONVERSATION,
                    number("amount", 1, 9_999_999).fixed(), ActionField.of("moveInDate", Kind.DATE).fixed());
            case PROPOSE_VISIT -> on(ActionTarget.Kind.CONVERSATION, ActionField.of("scheduledAt", Kind.DATE_TIME));
            case CONFIRM_VISIT, CANCEL_VISIT ->
                    on(ActionTarget.Kind.CONVERSATION, ActionField.of("scheduledAt", Kind.DATE_TIME).fixed());
            case BLOCK_CONTACT -> on(ActionTarget.Kind.CONVERSATION);
            case EDIT_PROFILE -> on(ActionTarget.Kind.NONE,
                    text("fullName", 2, 150),
                    ActionField.of("phone", Kind.PHONE).optional(),
                    text("city", 1, 100).optional());
            case BECOME_OWNER -> on(ActionTarget.Kind.NONE);
            case ADD_PROSPECT -> new ActionSpec(ActionTarget.Kind.NONE, AppRole.SEMSAR, prospect());
            case EDIT_PROSPECT -> new ActionSpec(ActionTarget.Kind.PROSPECT, AppRole.SEMSAR, prospect());
            case MOVE_PROSPECT -> new ActionSpec(ActionTarget.Kind.PROSPECT, AppRole.SEMSAR,
                    List.of(choice("stage", ProspectStage.values())));
        };
    }

    Optional<ActionField> field(String name) {
        return fields.stream().filter(field -> field.name().equals(name)).findFirst();
    }

    private static ActionField[] report() {
        return new ActionField[]{
                choice("reason", ReportReason.values()), longText("details", 1, 500).optional()};
    }

    private static List<ActionField> prospect() {
        return List.of(
                text("name", 1, 120),
                ActionField.of("phone", Kind.PHONE).optional(),
                longText("notes", 1, 2000).optional());
    }

    private static ActionSpec on(ActionTarget.Kind target, ActionField... fields) {
        return new ActionSpec(target, null, Arrays.asList(fields));
    }
}
