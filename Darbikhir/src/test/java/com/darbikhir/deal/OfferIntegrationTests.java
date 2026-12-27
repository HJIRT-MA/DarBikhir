package com.darbikhir.deal;

import com.darbikhir.deal.entity.Offer;
import com.darbikhir.deal.entity.OfferStatus;
import com.darbikhir.deal.repository.OfferRepository;
import com.darbikhir.deal.service.OfferService;
import com.darbikhir.user.entity.UserStatus;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class OfferIntegrationTests extends DealIntegrationTest {

    @Autowired
    private OfferRepository offerRepository;

    @Autowired
    private OfferService offerService;

    @Autowired
    private PlatformTransactionManager transactionManager;

    @Test
    void anOfferIsCounteredThenAcceptedWithoutLosingTheHistory(CapturedOutput output) throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String first = idOf(propose(seeker, conversation, 4000));
        String second = idOf(counter(owner, conversation, first, 4300.25));
        answer(seeker, conversation, second, "accept")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ACCEPTED"));

        thread(owner, conversation)
                .andExpect(jsonPath("$.offers[*].status", contains("COUNTERED", "ACCEPTED")))
                .andExpect(jsonPath("$.offers[*].amount", contains(4000.0, 4300.25)))
                .andExpect(jsonPath("$.offers[*].mine", contains(false, true)))
                .andExpect(jsonPath("$.offers[*].number", contains(2, 3)))
                .andExpect(jsonPath("$.offers[1].previousId").value(first));
        // Nothing is signed: the members may still negotiate.
        propose(seeker, conversation, 4200).andExpect(status().isCreated());
        assertThat(output.getOut())
                .contains("event=OFFER_SETTLED offerId=" + second)
                // The decimals matter: a random identifier can contain "4300".
                .doesNotContain("4300.25");
    }

    @Test
    void onlyTheReceiverAnswersAndOnlyTheAuthorWithdraws() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String offer = idOf(propose(seeker, conversation, 4000));
        for (String action : List.of("accept", "refuse")) {
            answer(seeker, conversation, offer, action).andExpect(status().is(422));
        }
        counter(seeker, conversation, offer, 100).andExpect(status().is(422));
        answer(owner, conversation, offer, "cancel").andExpect(status().is(422));

        for (Member member : List.of(stranger, admin)) {
            propose(member, conversation, 1).andExpect(status().isNotFound());
            for (String action : List.of("accept", "refuse", "cancel")) {
                answer(member, conversation, offer, action).andExpect(status().isNotFound());
            }
            counter(member, conversation, offer, 1).andExpect(status().isNotFound());
        }
        answer(VISITOR, conversation, offer, "accept").andExpect(status().isUnauthorized());

        // The offer of another conversation cannot be reached through one's own.
        String otherConversation = idOf(contact(stranger, publishedListing(owner), "Bonjour"));
        answer(owner, otherConversation, offer, "accept").andExpect(status().isNotFound());

        setStatus(owner, UserStatus.SUSPENDED);
        answer(owner, conversation, offer, "accept").andExpect(status().isForbidden());
        setStatus(owner, UserStatus.ACTIVE);
        answer(seeker, conversation, offer, "cancel").andExpect(jsonPath("$.status").value("CANCELLED"));
    }

    @Test
    void oneOfferWaitsAtATime() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String offer = idOf(propose(seeker, conversation, 4000));
        propose(seeker, conversation, 4100).andExpect(status().isConflict());
        propose(owner, conversation, 4400).andExpect(status().isConflict());
        answer(owner, conversation, offer, "refuse").andExpect(jsonPath("$.status").value("REFUSED"));

        for (String action : List.of("accept", "refuse")) {
            answer(owner, conversation, offer, action).andExpect(status().isConflict());
        }
        answer(seeker, conversation, offer, "cancel").andExpect(status().isConflict());
        counter(owner, conversation, offer, 4400).andExpect(status().isConflict());
        propose(owner, conversation, 4400).andExpect(status().isCreated());
    }

    @Test
    void invalidOffersAreRefused() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String path = "/conversations/" + conversation + "/offers";
        for (String json : List.of("{}", "{\"amount\": 0}", "{\"amount\": -5}", "{\"amount\": 10.123}",
                "{\"amount\": 4000, \"moveInDate\": \"%s\"}".formatted(LocalDate.now().minusDays(2)))) {
            create(seeker, path, json).andExpect(status().isBadRequest());
        }
        create(seeker, path, "{\"amount\": 4000, \"moveInDate\": \"%s\"}".formatted(LocalDate.now().plusDays(20)))
                .andExpect(status().isCreated());
    }

    @Test
    void anExpiredOfferIsNeverAcceptedEvenBeforeTheJobRuns() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String offer = idOf(propose(seeker, conversation, 4000));
        letExpire(offer);

        assertThat(storedStatus(offer)).isEqualTo("PENDING");
        answer(owner, conversation, offer, "accept").andExpect(status().isConflict());
        counter(owner, conversation, offer, 4200).andExpect(status().isConflict());
        thread(seeker, conversation).andExpect(jsonPath("$.offers[0].status").value("EXPIRED"));

        // It does not prevent a new offer.
        propose(seeker, conversation, 4100).andExpect(status().isCreated());
        assertThat(storedStatus(offer)).isEqualTo("EXPIRED");
    }

    @Test
    void theJobRecordsOverdueOffersOnly() throws Exception {
        String overdue = idOf(propose(seeker, conversationAbout(publishedListing(owner)), 4000));
        String waiting = idOf(propose(seeker, conversationAbout(publishedListing(owner)), 4000));
        letExpire(overdue);
        assertThat(offerService.expireOverdue()).isEqualTo(1);
        assertThat(storedStatus(overdue)).isEqualTo("EXPIRED");
        assertThat(storedStatus(waiting)).isEqualTo("PENDING");
    }

    @Test
    void simultaneousAnswersGiveOneResult() throws Exception {
        for (int round = 0; round < 5; round++) {
            Member someone = member("Demandeur");
            String conversation = idOf(contact(someone, publishedListing(owner), "Bonjour"));
            String offer = idOf(propose(someone, conversation, 4000));
            List<Integer> statuses = together(List.of(
                    () -> answer(owner, conversation, offer, "accept"),
                    () -> answer(owner, conversation, offer, "accept"),
                    () -> answer(owner, conversation, offer, "refuse"),
                    () -> answer(someone, conversation, offer, "cancel")));
            assertThat(statuses).containsOnlyOnce(200).containsOnly(200, 409);
        }
    }

    @Test
    void simultaneousOffersAndCountersLeaveOnePending() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        assertThat(together(List.of(
                () -> propose(seeker, conversation, 4000),
                () -> propose(owner, conversation, 4400)))).containsExactlyInAnyOrder(201, 409);

        String other = conversationAbout(publishedListing(owner));
        String offer = idOf(propose(seeker, other, 4000));
        assertThat(together(List.of(
                () -> counter(owner, other, offer, 4300),
                () -> counter(owner, other, offer, 4400)))).containsExactlyInAnyOrder(201, 409);
        thread(seeker, other).andExpect(jsonPath("$.offers", hasSize(2)));
    }

    /** The version number protects the offer even without the lock on the conversation. */
    @Test
    void anAnswerBasedOnAnOutdatedOfferIsRefused() throws Exception {
        UUID id = UUID.fromString(idOf(propose(seeker, conversationAbout(publishedListing(owner)), 4000)));
        TransactionTemplate first = new TransactionTemplate(transactionManager);
        TransactionTemplate second = new TransactionTemplate(transactionManager);
        second.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);

        assertThatThrownBy(() -> first.executeWithoutResult(outer -> {
            Offer outdated = offerRepository.findById(id).orElseThrow();
            second.executeWithoutResult(inner ->
                    offerRepository.findById(id).orElseThrow().settle(OfferStatus.REFUSED));
            outdated.settle(OfferStatus.ACCEPTED);
        })).isInstanceOf(OptimisticLockingFailureException.class);
        assertThat(storedStatus(id.toString())).isEqualTo("REFUSED");
    }

    @Test
    void aBlockStopsOffersButStillAllowsToRefuseOrWithdraw() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        String offer = idOf(propose(seeker, conversation, 4000));
        change(seeker, "/conversations/" + conversation + "/block", null).andExpect(status().isNoContent());
        answer(owner, conversation, offer, "accept").andExpect(status().is(422));
        counter(owner, conversation, offer, 4200).andExpect(status().is(422));
        answer(owner, conversation, offer, "refuse").andExpect(status().isOk());
        propose(owner, conversation, 4200).andExpect(status().is(422));
        propose(seeker, conversation, 4200).andExpect(status().is(422));
    }

    @Test
    void anArchivedListingStopsTheNegotiation() throws Exception {
        String listing = publishedListing(owner);
        String conversation = conversationAbout(listing);
        String offer = idOf(propose(seeker, conversation, 4000));
        create(owner, "/listings/" + listing + "/archive", null).andExpect(status().isOk());
        answer(owner, conversation, offer, "accept").andExpect(status().is(422));
        counter(owner, conversation, offer, 4200).andExpect(status().is(422));
        answer(seeker, conversation, offer, "cancel").andExpect(status().isOk());
        propose(seeker, conversation, 4200).andExpect(status().is(422));
    }

    @Test
    void aMemberCannotFloodWithOffers() throws Exception {
        String conversation = conversationAbout(publishedListing(owner));
        for (int i = 0; i < 20; i++) {
            String offer = idOf(propose(seeker, conversation, 4000 + i));
            answer(seeker, conversation, offer, "cancel").andExpect(status().isOk());
        }
        propose(seeker, conversation, 5000).andExpect(status().isTooManyRequests());
        thread(seeker, conversation).andExpect(jsonPath("$.offers[?(@.status == 'PENDING')]", empty()));
    }

    // --- Helpers ---

    private ResultActions propose(Member member, String conversation, int amount) throws Exception {
        return create(member, "/conversations/" + conversation + "/offers", "{\"amount\": %d}".formatted(amount));
    }

    private ResultActions counter(Member member, String conversation, String offer, Number amount) throws Exception {
        return create(member, "/conversations/" + conversation + "/offers/" + offer + "/counter",
                "{\"amount\": %s}".formatted(amount));
    }

    private ResultActions answer(Member member, String conversation, String offer, String action) throws Exception {
        return create(member, "/conversations/" + conversation + "/offers/" + offer + "/" + action, null);
    }

    private void letExpire(String offer) {
        jdbc.update("UPDATE offers SET expires_at = created_at - INTERVAL '1' HOUR WHERE id = ?",
                UUID.fromString(offer));
    }

    private String storedStatus(String offer) {
        return jdbc.queryForObject("SELECT status FROM offers WHERE id = ?", String.class, UUID.fromString(offer));
    }
}
