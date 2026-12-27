package com.darbikhir.deal;

import com.darbikhir.user.entity.UserStatus;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class VisitIntegrationTests extends DealIntegrationTest {

    @Test
    void aVisitIsProposedConfirmedThenCancelled() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String visit = idOf(propose(seeker, conversation, Duration.ofDays(2)));
        act(seeker, conversation, visit, "confirm").andExpect(status().is(422));
        act(owner, conversation, visit, "confirm")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CONFIRMED"));
        act(owner, conversation, visit, "confirm").andExpect(status().isConflict());

        act(seeker, conversation, visit, "cancel").andExpect(jsonPath("$.status").value("CANCELLED"));
        act(owner, conversation, visit, "cancel").andExpect(status().isConflict());
        act(owner, conversation, visit, "confirm").andExpect(status().isConflict());
        propose(owner, conversation, Duration.ofDays(3)).andExpect(status().isCreated());
        thread(seeker, conversation)
                .andExpect(jsonPath("$.visits[*].status", contains("CANCELLED", "PROPOSED")))
                .andExpect(jsonPath("$.visits[*].mine", contains(true, false)));
    }

    @Test
    void theDateMustBeInTheComingYear() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        propose(seeker, conversation, Duration.ofHours(-1)).andExpect(status().isBadRequest());
        propose(seeker, conversation, Duration.ofDays(400)).andExpect(status().is(422));
        create(seeker, "/conversations/" + conversation + "/visits", "{}").andExpect(status().isBadRequest());

        String visit = idOf(propose(seeker, conversation, Duration.ofDays(1)));
        jdbc.update("UPDATE visits SET scheduled_at = created_at - INTERVAL '1' HOUR WHERE id = ?",
                UUID.fromString(visit));
        act(owner, conversation, visit, "confirm").andExpect(status().is(422));
        act(owner, conversation, visit, "cancel").andExpect(status().is(422));
    }

    @Test
    void otherMembersCannotReachAVisit() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String visit = idOf(propose(seeker, conversation, Duration.ofDays(2)));
        for (Member member : List.of(stranger, admin)) {
            propose(member, conversation, Duration.ofDays(2)).andExpect(status().isNotFound());
            act(member, conversation, visit, "confirm").andExpect(status().isNotFound());
            act(member, conversation, visit, "cancel").andExpect(status().isNotFound());
        }
        act(VISITOR, conversation, visit, "confirm").andExpect(status().isUnauthorized());
        String otherConversation = idOf(contact(stranger, publishedListing(owner), "Bonjour"));
        act(owner, otherConversation, visit, "confirm").andExpect(status().isNotFound());
        setStatus(owner, UserStatus.SUSPENDED);
        act(owner, conversation, visit, "confirm").andExpect(status().isForbidden());
    }

    @Test
    void aBlockStopsVisitsButStillAllowsToCancel() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String visit = idOf(propose(seeker, conversation, Duration.ofDays(2)));
        change(owner, "/conversations/" + conversation + "/block", null).andExpect(status().isNoContent());
        act(owner, conversation, visit, "confirm").andExpect(status().is(422));
        propose(seeker, conversation, Duration.ofDays(3)).andExpect(status().is(422));
        act(seeker, conversation, visit, "cancel").andExpect(status().isOk());
    }

    @Test
    void anArchivedListingStopsVisitsButStillAllowsToCancel() throws Exception {
        String listing = publishedListing(owner);
        String conversation = conversationAbout(listing);
        String visit = idOf(propose(seeker, conversation, Duration.ofDays(2)));
        create(owner, "/listings/" + listing + "/archive", null).andExpect(status().isOk());
        propose(seeker, conversation, Duration.ofDays(3)).andExpect(status().is(422));
        act(owner, conversation, visit, "confirm").andExpect(status().is(422));
        thread(owner, conversation).andExpect(jsonPath("$.visits[0].status").value("PROPOSED"));
        act(owner, conversation, visit, "cancel").andExpect(status().isOk());
    }

    @Test
    void aListingHiddenByModerationStopsVisits() throws Exception {
        String listing = publishedListing(owner);
        String conversation = conversationAbout(listing);
        String visit = idOf(propose(seeker, conversation, Duration.ofDays(2)));
        hideListing(listing);
        act(owner, conversation, visit, "confirm").andExpect(status().is(422));
        act(seeker, conversation, visit, "cancel").andExpect(status().isOk());
    }

    @Test
    void confirmingAndCancellingTogetherEndsCancelled() throws Exception {
        for (int round = 0; round < 5; round++) {
            Member someone = member("Demandeur");
            String conversation = idOf(contact(someone, publishedListing(owner), "Bonjour"));
            String visit = idOf(propose(someone, conversation, Duration.ofDays(2)));
            List<Integer> statuses = together(List.of(
                    () -> act(someone, conversation, visit, "cancel"),
                    () -> act(owner, conversation, visit, "confirm")));
            // Confirmed then cancelled, or cancelled first and the confirmation is refused.
            assertThat(statuses.getFirst()).isEqualTo(200);
            assertThat(statuses.getLast()).isIn(200, 409);
            thread(owner, conversation).andExpect(jsonPath("$.visits[0].status").value("CANCELLED"));
        }
    }

    private ResultActions propose(Member member, String conversation, Duration delay) throws Exception {
        return create(member, "/conversations/" + conversation + "/visits",
                "{\"scheduledAt\": \"%s\"}".formatted(Instant.now().plus(delay)));
    }

    private ResultActions act(Member member, String conversation, String visit, String action) throws Exception {
        return create(member, "/conversations/" + conversation + "/visits/" + visit + "/" + action, null);
    }
}
