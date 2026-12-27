package com.darbikhir.crm;

import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.user.entity.UserStatus;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

import java.util.List;
import java.util.UUID;

import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class CrmIntegrationTests extends ApiIntegrationTest {

    private static final String PROSPECTS = "/crm/prospects";

    private final Member semsar = member("Hicham Alaoui", "SEMSAR");
    private final Member otherSemsar = member("Nadia Fassi", "SEMSAR");

    @Test
    void aProspectMovesThroughTheStages() throws Exception {
        String id = idOf(add(semsar, "Yassine", null, null)
                .andExpect(jsonPath("$.stage").value("NEW")));
        change(semsar, PROSPECTS + "/" + id, """
                {"name": "Yassine B.", "phone": "+212 6 12 34 56 78", "notes": "Cherche un T2"}
                """)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.notes").value("Cherche un T2"));
        for (String stage : List.of("CONTACTED", "VISIT", "NEGOTIATION", "WON", "LOST", "NEW", "VISIT")) {
            move(semsar, id, stage).andExpect(status().isOk()).andExpect(jsonPath("$.stage").value(stage));
        }
        read(semsar, PROSPECTS).andExpect(jsonPath("$.content", empty()));
        read(semsar, PROSPECTS + "?stage=VISIT")
                .andExpect(jsonPath("$.content[*].name", contains("Yassine B.")));

        remove(semsar, PROSPECTS + "/" + id).andExpect(status().isNoContent());
        remove(semsar, PROSPECTS + "/" + id).andExpect(status().isNotFound());
    }

    @Test
    void theDashboardCountsOnlyTheSemsarsOwnData() throws Exception {
        add(semsar, "Un", null, null).andExpect(status().isCreated());
        add(semsar, "Deux", null, null).andExpect(status().isCreated());
        move(semsar, idOf(add(semsar, "Trois", null, null)), "WON").andExpect(status().isOk());
        add(otherSemsar, "Autre", null, null).andExpect(status().isCreated());
        publishedListing(semsar);
        draftListing(semsar);
        publishedListing(otherSemsar);

        read(semsar, "/crm/dashboard")
                .andExpect(jsonPath("$.prospects.NEW").value(2))
                .andExpect(jsonPath("$.prospects.WON").value(1))
                .andExpect(jsonPath("$.prospects.LOST").value(0))
                .andExpect(jsonPath("$.publishedListings").value(1));
    }

    @Test
    void prospectsOfAnotherSemsarDoNotExist() throws Exception {
        String path = PROSPECTS + "/" + idOf(add(semsar, "Yassine", null, null));
        change(otherSemsar, path, "{\"name\": \"Volé\"}").andExpect(status().isNotFound());
        change(otherSemsar, path + "/stage", "{\"stage\": \"WON\"}").andExpect(status().isNotFound());
        remove(otherSemsar, path).andExpect(status().isNotFound());
        read(otherSemsar, PROSPECTS).andExpect(jsonPath("$.content", empty()));
        read(semsar, PROSPECTS).andExpect(jsonPath("$.content[*].name", contains("Yassine")));
    }

    @Test
    void onlyActiveSemsarsUseTheCrm() throws Exception {
        String path = PROSPECTS + "/" + idOf(add(semsar, "Yassine", null, null));
        for (Member member : List.of(member("Membre"), member("Propriétaire", "OWNER"), member("Admin", "ADMIN"))) {
            read(member, PROSPECTS).andExpect(status().isForbidden());
            read(member, "/crm/dashboard").andExpect(status().isForbidden());
            add(member, "Client", null, null).andExpect(status().isForbidden());
            remove(member, path).andExpect(status().isForbidden());
        }
        read(VISITOR, PROSPECTS).andExpect(status().isUnauthorized());
        setStatus(semsar, UserStatus.SUSPENDED);
        read(semsar, PROSPECTS).andExpect(status().isForbidden());
    }

    @Test
    void linksPointToTheSemsarsOwnListingsAndConversations() throws Exception {
        Member seeker = member("Yassine Berrada");
        String listing = publishedListing(semsar);
        String conversation = conversationAbout(seeker, listing);
        String id = idOf(add(semsar, "Yassine", listing, conversation)
                .andExpect(jsonPath("$.listingTitle").value("Appartement à Maârif"))
                .andExpect(jsonPath("$.conversationId").value(conversation)));

        String otherListing = publishedListing(otherSemsar);
        String otherConversation = conversationAbout(seeker, otherListing);
        add(semsar, "Yassine", otherListing, null).andExpect(status().isNotFound());
        add(semsar, "Yassine", null, otherConversation).andExpect(status().isNotFound());
        add(semsar, "Yassine", UUID.randomUUID().toString(), null).andExpect(status().isNotFound());

        change(semsar, PROSPECTS + "/" + id, "{\"name\": \"Yassine\"}")
                .andExpect(jsonPath("$.listingId").value(nullValue()))
                .andExpect(jsonPath("$.conversationId").value(nullValue()));
    }

    @Test
    void invalidProspectsAreRefused() throws Exception {
        for (String json : List.of("{}", "{\"name\": \" \"}", "{\"name\": \"Y\", \"phone\": \"<script>\"}",
                "{\"name\": \"Y\", \"notes\": \"%s\"}".formatted("a".repeat(2001)))) {
            create(semsar, PROSPECTS, json).andExpect(status().isBadRequest());
        }
        String id = idOf(add(semsar, "Yassine", null, null));
        move(semsar, id, "UNKNOWN").andExpect(status().isBadRequest());
        read(semsar, PROSPECTS + "?stage=UNKNOWN").andExpect(status().isBadRequest());
    }

    /** The prospects come back when a withdrawn semsar is verified again. */
    @Test
    void aWithdrawalClosesTheCrmButKeepsTheProspects() throws Exception {
        Member verified = member("Vérifié");
        Member admin = member("Modératrice", "ADMIN");
        String application = verifiedSemsar(verified, admin);
        add(verified, "Yassine", null, null).andExpect(status().isCreated());
        create(admin, "/admin/semsar-applications/" + application + "/revocation", "{\"reason\": \"Fin\"}")
                .andExpect(status().isOk());
        read(verified, PROSPECTS).andExpect(status().isForbidden());
        verifiedSemsar(verified, admin);
        read(verified, PROSPECTS).andExpect(jsonPath("$.content[*].name", contains("Yassine")));
    }

    // --- Helpers ---

    private ResultActions add(Member member, String name, String listing, String conversation) throws Exception {
        return create(member, PROSPECTS, "{\"name\": \"%s\", \"listingId\": %s, \"conversationId\": %s}"
                .formatted(name, quoted(listing), quoted(conversation)));
    }

    private ResultActions move(Member member, String prospect, String stage) throws Exception {
        return change(member, PROSPECTS + "/" + prospect + "/stage", "{\"stage\": \"%s\"}".formatted(stage));
    }

    private String conversationAbout(Member seeker, String listing) throws Exception {
        return idOf(create(seeker, "/conversations",
                "{\"listingId\": \"%s\", \"message\": \"Bonjour\"}".formatted(listing)));
    }

    private static String quoted(String id) {
        return id == null ? "null" : "\"" + id + "\"";
    }
}
