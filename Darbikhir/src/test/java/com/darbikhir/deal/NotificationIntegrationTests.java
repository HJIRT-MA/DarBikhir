package com.darbikhir.deal;

import com.darbikhir.user.entity.UserStatus;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class NotificationIntegrationTests extends DealIntegrationTest {

    @Test
    void unreadMessagesOfAConversationGiveOneNotificationWithoutTheirText() throws Exception {
        String listing = publishedListing(owner);
        String conversation = idOf(contact(seeker, listing, "Texte confidentiel"));
        send(seeker, conversation, "Encore confidentiel").andExpect(status().isCreated());

        read(owner, "/notifications")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content", hasSize(1)))
                .andExpect(jsonPath("$.content[0].type").value("NEW_MESSAGE"))
                .andExpect(jsonPath("$.content[0].actorName").value("Yassine Berrada"))
                .andExpect(jsonPath("$.content[0].listingTitle").value("Appartement à Maârif"))
                .andExpect(jsonPath("$.content[0].conversationId").value(conversation))
                .andExpect(jsonPath("$.content[0].read").value(false))
                .andExpect(content().string(not(containsString("onfidentiel"))));
        unread(owner, 1);
        unread(seeker, 0);
        read(owner, "/conversations").andExpect(jsonPath("$.content[0].hasNews").value(true));

        // Marking an older state as read keeps the notification.
        change(owner, "/conversations/" + conversation + "/read", "{\"number\": 1}")
                .andExpect(status().isNoContent());
        unread(owner, 1);
        change(owner, "/conversations/" + conversation + "/read", "{\"number\": 2}")
                .andExpect(status().isNoContent());
        unread(owner, 0);
        read(owner, "/conversations").andExpect(jsonPath("$.content[0].hasNews").value(false));

        send(seeker, conversation, "Et encore").andExpect(status().isCreated());
        read(owner, "/notifications").andExpect(jsonPath("$.content", hasSize(2)));
        unread(owner, 1);
    }

    @Test
    void offersAndVisitsNotifyTheOtherMember() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String offers = "/conversations/" + conversation + "/offers";
        String visits = "/conversations/" + conversation + "/visits";

        String first = idOf(create(seeker, offers, "{\"amount\": 4000}"));
        latest(owner, "OFFER_RECEIVED");
        String second = idOf(create(owner, offers + "/" + first + "/counter", "{\"amount\": 4300.25}"));
        latest(seeker, "OFFER_COUNTERED");
        create(seeker, offers + "/" + second + "/accept", null).andExpect(status().isOk());
        latest(owner, "OFFER_ACCEPTED");
        String third = idOf(create(seeker, offers, "{\"amount\": 4200}"));
        create(owner, offers + "/" + third + "/refuse", null).andExpect(status().isOk());
        latest(seeker, "OFFER_REFUSED");
        String fourth = idOf(create(seeker, offers, "{\"amount\": 4250}"));
        latest(owner, "OFFER_RECEIVED");
        create(seeker, offers + "/" + fourth + "/cancel", null).andExpect(status().isOk());
        latest(owner, "OFFER_CANCELLED");

        String visit = idOf(create(owner, visits,
                "{\"scheduledAt\": \"%s\"}".formatted(Instant.now().plus(Duration.ofDays(2)))));
        latest(seeker, "VISIT_PROPOSED");
        create(seeker, visits + "/" + visit + "/confirm", null).andExpect(status().isOk());
        latest(owner, "VISIT_CONFIRMED");
        create(owner, visits + "/" + visit + "/cancel", null).andExpect(status().isOk());
        latest(seeker, "VISIT_CANCELLED");
        // The decimals matter: a random identifier can contain "4300".
        read(owner, "/notifications").andExpect(content().string(not(containsString("4300.25"))));
    }

    @Test
    void aRefusedActionNotifiesNobody() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String offers = "/conversations/" + conversation + "/offers";
        idOf(create(seeker, offers, "{\"amount\": 4000}"));
        unread(owner, 2);
        create(seeker, offers, "{\"amount\": 4100}").andExpect(status().isConflict());
        change(owner, "/conversations/" + conversation + "/block", null).andExpect(status().isNoContent());
        send(seeker, conversation, "Bonjour ?").andExpect(status().is(422));
        unread(owner, 2);
        unread(seeker, 0);
    }

    @Test
    void notificationsArePrivate() throws Exception {
        conversationAbout(publishedListing(owner));
        String id = JsonPath.read(read(owner, "/notifications").andReturn().getResponse().getContentAsString(),
                "$.content[0].id");
        for (Member member : List.of(seeker, stranger, admin)) {
            read(member, "/notifications").andExpect(jsonPath("$.content", empty()));
            change(member, "/notifications/" + id + "/read", null).andExpect(status().isNotFound());
            change(member, "/notifications/read-all", null).andExpect(status().isNoContent());
        }
        read(VISITOR, "/notifications").andExpect(status().isUnauthorized());
        read(VISITOR, "/notifications/unread-count").andExpect(status().isUnauthorized());
        unread(owner, 1);

        change(owner, "/notifications/" + id + "/read", null).andExpect(status().isNoContent());
        change(owner, "/notifications/" + id + "/read", null).andExpect(status().isNoContent());
        unread(owner, 0);
        change(owner, "/notifications/" + UUID.randomUUID() + "/read", null).andExpect(status().isNotFound());

        conversationAbout(publishedListing(owner));
        conversationAbout(publishedListing(owner));
        unread(owner, 2);
        change(owner, "/notifications/read-all", null).andExpect(status().isNoContent());
        unread(owner, 0);
        setStatus(owner, UserStatus.SUSPENDED);
        read(owner, "/notifications").andExpect(status().isForbidden());
    }

    @Test
    void authorsLearnThatTheirContentWasHiddenOrRestored() throws Exception {
        String listing = publishedListing(owner);
        hideListing(listing);
        latest(owner, "LISTING_HIDDEN")
                .andExpect(jsonPath("$.content[0].listingId").value(listing))
                .andExpect(jsonPath("$.content[0].actorName").value(nullValue()));
        restore("LISTING", listing);
        latest(owner, "LISTING_RESTORED");

        String post = idOf(create(owner, "/communities/casablanca/posts",
                "{\"title\": \"Une question\", \"body\": \"Texte\"}"));
        String comment = idOf(create(owner, "/posts/" + post + "/comments", "{\"body\": \"Précision\"}"));
        hide("COMMENT", comment);
        latest(owner, "COMMENT_HIDDEN").andExpect(jsonPath("$.content[0].postId").value(post));
        restore("COMMENT", comment);
        latest(owner, "COMMENT_RESTORED");
        hide("POST", post);
        latest(owner, "POST_HIDDEN").andExpect(jsonPath("$.content[0].postId").value(post));
        restore("POST", post);
        latest(owner, "POST_RESTORED");
        unread(stranger, 0);
    }

    @Test
    void namesOfSuspendedMembersAndHiddenListingsAreMasked() throws Exception {
        String listing = publishedListing(owner);
        String conversation = conversationAbout(listing);
        send(owner, conversation, "Bonjour").andExpect(status().isCreated());
        hideListing(listing);
        setStatus(owner, UserStatus.SUSPENDED);
        latest(seeker, "NEW_MESSAGE")
                .andExpect(jsonPath("$.content[0].actorName").value(nullValue()))
                .andExpect(jsonPath("$.content[0].listingTitle").value(nullValue()));
    }

    // --- Helpers ---

    private void unread(Member member, int expected) throws Exception {
        String body = read(member, "/notifications/unread-count").andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(JsonPath.<Integer>read(body, "$.count")).isEqualTo(expected);
    }

    /** Sets the older notifications back in time: two of them may share the same clock tick. */
    private ResultActions latest(Member member, String type) throws Exception {
        ResultActions result = read(member, "/notifications").andExpect(jsonPath("$.content[0].type").value(type));
        jdbc.update("UPDATE notifications SET created_at = created_at - INTERVAL '1' HOUR");
        return result;
    }

    private void hide(String type, String target) throws Exception {
        String report = idOf(create(stranger, "/reports",
                "{\"targetType\": \"%s\", \"targetId\": \"%s\", \"reason\": \"SPAM\"}".formatted(type, target)));
        create(admin, "/admin/reports/" + report + "/decision", "{\"action\": \"HIDE\", \"note\": \"Spam\"}")
                .andExpect(status().isOk());
    }

    private void restore(String type, String target) throws Exception {
        create(admin, "/admin/hidden-contents/" + type + "/" + target + "/restore", null)
                .andExpect(status().isNoContent());
    }
}
