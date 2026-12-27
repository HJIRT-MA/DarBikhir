package com.darbikhir.deal;

import com.darbikhir.user.entity.UserStatus;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.test.web.servlet.ResultActions;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class ConversationIntegrationTests extends DealIntegrationTest {

    @Test
    void aSeekerContactsAnOwnerOncePerListing(CapturedOutput output) throws Exception {
        String listing = publishedListing(owner);
        String conversation = idOf(contact(seeker, listing, "Bonjour, texte privé"));
        send(owner, conversation, "Bonjour Yassine").andExpect(status().isCreated());
        assertThat(idOf(contact(seeker, listing, "Toujours libre ?"))).isEqualTo(conversation);
        assertThat(idOf(contact(stranger, listing, "Moi aussi"))).isNotEqualTo(conversation);

        thread(seeker, conversation)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.messages[*].body",
                        contains("Bonjour, texte privé", "Bonjour Yassine", "Toujours libre ?")))
                .andExpect(jsonPath("$.messages[*].number", contains(1, 2, 3)))
                .andExpect(jsonPath("$.messages[*].mine", contains(true, false, true)))
                .andExpect(jsonPath("$.conversation.otherName").value("Salma Idrissi"))
                .andExpect(jsonPath("$.conversation.listingTitle").value("Appartement à Maârif"))
                .andExpect(jsonPath("$.conversation.owner").value(false))
                .andExpect(jsonPath("$.conversation.canPropose").value(true));
        read(owner, "/conversations").andExpect(jsonPath("$.content", hasSize(2)));
        read(seeker, "/conversations?listingId=" + listing).andExpect(jsonPath("$.content", hasSize(1)));
        read(seeker, "/conversations?listingId=" + UUID.randomUUID()).andExpect(jsonPath("$.content", empty()));
        assertThat(output.getOut()).doesNotContain("texte privé");
    }

    @Test
    void onlyTheParticipantsReachAConversation() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String path = "/conversations/" + conversation;
        for (Member member : List.of(stranger, admin)) {
            thread(member, conversation).andExpect(status().isNotFound());
            read(member, path + "/messages?before=10").andExpect(status().isNotFound());
            send(member, conversation, "Je m'invite").andExpect(status().isNotFound());
            change(member, path + "/read", "{\"number\": 1}").andExpect(status().isNotFound());
            change(member, path + "/block", null).andExpect(status().isNotFound());
            remove(member, path + "/block").andExpect(status().isNotFound());
            read(member, "/conversations").andExpect(jsonPath("$.content", empty()));
        }
        thread(VISITOR, conversation).andExpect(status().isUnauthorized());
        read(VISITOR, "/conversations").andExpect(status().isUnauthorized());
        send(VISITOR, conversation, "Bonjour").andExpect(status().isUnauthorized());
        thread(seeker, UUID.randomUUID().toString()).andExpect(status().isNotFound());

        setStatus(seeker, UserStatus.SUSPENDED);
        thread(seeker, conversation).andExpect(status().isForbidden());
        send(seeker, conversation, "Bonjour").andExpect(status().isForbidden());
    }

    @Test
    void invalidContactsAreRefused() throws Exception {
        String listing = publishedListing(owner);
        contact(owner, listing, "Je me parle").andExpect(status().is(422));
        contact(seeker, draftListing(owner), "Bonjour").andExpect(status().isNotFound());
        contact(seeker, UUID.randomUUID().toString(), "Bonjour").andExpect(status().isNotFound());
        contact(seeker, listing, " ").andExpect(status().isBadRequest());
        contact(seeker, listing, "a".repeat(2001)).andExpect(status().isBadRequest());
        contact(VISITOR, listing, "Bonjour").andExpect(status().isUnauthorized());
        read(seeker, "/conversations").andExpect(jsonPath("$.content", empty()));
    }

    @Test
    void messagesAreReadStepByStep() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        for (int i = 2; i <= 55; i++) {
            send(i % 2 == 0 ? owner : seeker, conversation, "Message " + i).andExpect(status().isCreated());
        }
        thread(seeker, conversation)
                .andExpect(jsonPath("$.messages", hasSize(50)))
                .andExpect(jsonPath("$.messages[0].number").value(6))
                .andExpect(jsonPath("$.hasOlder").value(true));
        read(seeker, "/conversations/" + conversation + "/messages?before=6")
                .andExpect(jsonPath("$.messages[*].number", contains(1, 2, 3, 4, 5)))
                .andExpect(jsonPath("$.hasOlder").value(false));
        read(seeker, "/conversations/" + conversation + "/thread?after=53")
                .andExpect(jsonPath("$.messages[*].number", contains(54, 55)));
        read(seeker, "/conversations/" + conversation + "/thread?after=55")
                .andExpect(jsonPath("$.messages", empty()));
    }

    @Test
    void unreadMessagesAreCountedPerMember() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        send(seeker, conversation, "Vous êtes là ?").andExpect(status().isCreated());
        read(owner, "/conversations")
                .andExpect(jsonPath("$.content[0].unreadCount").value(2))
                .andExpect(jsonPath("$.content[0].lastMessage.body").value("Vous êtes là ?"));
        read(seeker, "/conversations").andExpect(jsonPath("$.content[0].unreadCount").value(0));

        String read = "/conversations/" + conversation + "/read";
        change(owner, read, "{\"number\": 1}").andExpect(status().isNoContent());
        read(owner, "/conversations").andExpect(jsonPath("$.content[0].unreadCount").value(1));
        // A number from the future must not hide the next messages, and reading never goes backwards.
        change(owner, read, "{\"number\": 999}").andExpect(status().isNoContent());
        change(owner, read, "{\"number\": 0}").andExpect(status().isNoContent());
        read(owner, "/conversations").andExpect(jsonPath("$.content[0].unreadCount").value(0));
        send(seeker, conversation, "Encore").andExpect(status().isCreated());
        read(owner, "/conversations").andExpect(jsonPath("$.content[0].unreadCount").value(1));
        change(owner, read, "{\"number\": -1}").andExpect(status().isBadRequest());
        change(owner, read, "{}").andExpect(status().isBadRequest());
    }

    @Test
    void theLatestConversationComesFirst() throws Exception {
        String first = conversationAbout(publishedListing(owner));
        String second = conversationAbout(publishedListing(owner));
        jdbc.update("UPDATE conversations SET last_activity_at = last_activity_at - INTERVAL '1' HOUR WHERE id IN (?, ?)",
                UUID.fromString(first), UUID.fromString(second));
        send(owner, first, "Réponse").andExpect(status().isCreated());
        read(seeker, "/conversations").andExpect(jsonPath("$.content[*].id", contains(first, second)));
    }

    @Test
    void aBlockStopsNewMessagesInBothDirections(CapturedOutput output) throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String otherListing = publishedListing(owner);
        String block = "/conversations/" + conversation + "/block";
        change(owner, block, null).andExpect(status().isNoContent());
        change(owner, block, null).andExpect(status().isNoContent());

        send(owner, conversation, "Encore moi").andExpect(status().is(422));
        send(seeker, conversation, "Pourquoi ?").andExpect(status().is(422));
        contact(seeker, otherListing, "Par ici ?").andExpect(status().is(422));
        thread(owner, conversation)
                .andExpect(jsonPath("$.messages", hasSize(1)))
                .andExpect(jsonPath("$.conversation.blockedByMe").value(true))
                .andExpect(jsonPath("$.conversation.canWrite").value(false));
        thread(seeker, conversation)
                .andExpect(jsonPath("$.messages", hasSize(1)))
                .andExpect(jsonPath("$.conversation.blockedByMe").value(false))
                .andExpect(jsonPath("$.conversation.canWrite").value(false));
        // The block does not concern anybody else.
        contact(stranger, otherListing, "Bonjour").andExpect(status().isCreated());

        // The blocked member cannot lift the block.
        remove(seeker, block).andExpect(status().isNoContent());
        send(seeker, conversation, "Et maintenant ?").andExpect(status().is(422));
        remove(owner, block).andExpect(status().isNoContent());
        send(seeker, conversation, "Merci").andExpect(status().isCreated());
        assertThat(output.getOut())
                .containsOnlyOnce("SECURITY_AUDIT event=CONTACT_BLOCKED")
                .containsOnlyOnce("SECURITY_AUDIT event=CONTACT_UNBLOCKED");
    }

    @Test
    void anArchivedListingKeepsItsConversations() throws Exception {
        String listing = publishedListing(owner);
        String conversation = conversationAbout(listing);
        create(owner, "/listings/" + listing + "/archive", null).andExpect(status().isOk());
        send(seeker, conversation, "Merci pour tout").andExpect(status().isCreated());
        thread(seeker, conversation)
                .andExpect(jsonPath("$.messages", hasSize(2)))
                .andExpect(jsonPath("$.conversation.listingTitle").value("Appartement à Maârif"))
                .andExpect(jsonPath("$.conversation.canWrite").value(true))
                .andExpect(jsonPath("$.conversation.canPropose").value(false));
        contact(stranger, listing, "Trop tard ?").andExpect(status().isNotFound());
    }

    @Test
    void aListingHiddenByAModeratorClosesItsConversations() throws Exception {
        String listing = publishedListing(owner);
        String conversation = conversationAbout(listing);
        hideListing(listing);

        send(owner, conversation, "Écrivez-moi ailleurs").andExpect(status().is(422));
        send(seeker, conversation, "Bonjour ?").andExpect(status().is(422));
        thread(seeker, conversation)
                .andExpect(jsonPath("$.messages", hasSize(1)))
                .andExpect(jsonPath("$.conversation.listingTitle").value(nullValue()))
                .andExpect(jsonPath("$.conversation.canWrite").value(false));
        thread(owner, conversation)
                .andExpect(jsonPath("$.conversation.listingTitle").value("Appartement à Maârif"));
    }

    @Test
    void messagesOfASuspendedMemberAreHiddenThenComeBack() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        send(owner, conversation, "Payez d'avance").andExpect(status().isCreated());
        setStatus(owner, UserStatus.SUSPENDED);
        thread(seeker, conversation)
                .andExpect(jsonPath("$.messages[0].body").value("Bonjour"))
                .andExpect(jsonPath("$.messages[1].body").value(nullValue()))
                .andExpect(jsonPath("$.conversation.otherName").value(nullValue()))
                .andExpect(jsonPath("$.conversation.canWrite").value(false));
        read(seeker, "/conversations")
                .andExpect(jsonPath("$.content[0].lastMessage.body").value(nullValue()));
        send(seeker, conversation, "Allô ?").andExpect(status().is(422));

        setStatus(owner, UserStatus.ACTIVE);
        thread(seeker, conversation).andExpect(jsonPath("$.messages[1].body").value("Payez d'avance"));
        send(seeker, conversation, "Allô ?").andExpect(status().isCreated());
    }

    @Test
    void simultaneousMessagesKeepOneConversationAndDistinctNumbers() throws Exception {
        String listing = publishedListing(owner);
        read(seeker, "/users/me").andExpect(status().isOk());
        List<Callable<ResultActions>> calls = new ArrayList<>();
        for (int i = 0; i < 6; i++) {
            String text = "Message " + i;
            calls.add(() -> contact(seeker, listing, text));
        }
        assertThat(together(calls)).containsOnly(201);
        read(owner, "/conversations")
                .andExpect(jsonPath("$.content", hasSize(1)))
                .andExpect(jsonPath("$.content[0].unreadCount").value(6))
                .andExpect(jsonPath("$.content[0].lastNumber").value(6));
    }

    @Test
    void aMemberCannotContactEverybody() throws Exception {
        for (int i = 0; i < 10; i++) {
            conversationAbout(publishedListing(owner));
        }
        String listing = publishedListing(owner);
        contact(seeker, listing, "Bonjour").andExpect(status().isTooManyRequests());
        read(seeker, "/conversations?listingId=" + listing).andExpect(jsonPath("$.content", empty()));
    }
}
