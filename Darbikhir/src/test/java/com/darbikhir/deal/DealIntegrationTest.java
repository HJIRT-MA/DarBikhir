package com.darbikhir.deal;

import com.darbikhir.support.ApiIntegrationTest;
import org.springframework.test.web.servlet.ResultActions;

import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** An owner with a published listing, and a seeker who contacts them. */
abstract class DealIntegrationTest extends ApiIntegrationTest {

    protected final Member owner = member("Salma Idrissi", "OWNER");
    protected final Member seeker = member("Yassine Berrada");
    protected final Member stranger = member("Karim Tazi", "OWNER");
    protected final Member admin = member("Modératrice", "ADMIN");

    protected ResultActions contact(Member member, String listing, String message) throws Exception {
        return create(member, "/conversations",
                "{\"listingId\": \"%s\", \"message\": \"%s\"}".formatted(listing, message));
    }

    protected ResultActions send(Member member, String conversation, String body) throws Exception {
        return create(member, "/conversations/" + conversation + "/messages", "{\"body\": \"%s\"}".formatted(body));
    }

    protected ResultActions thread(Member member, String conversation) throws Exception {
        return read(member, "/conversations/" + conversation + "/thread");
    }

    protected String conversationAbout(String listing) throws Exception {
        return idOf(contact(seeker, listing, "Bonjour"));
    }

    protected void hideListing(String listing) throws Exception {
        String report = idOf(create(stranger, "/reports",
                "{\"targetType\": \"LISTING\", \"targetId\": \"%s\", \"reason\": \"FRAUD\"}".formatted(listing)));
        create(admin, "/admin/reports/" + report + "/decision", "{\"action\": \"HIDE\", \"note\": \"Fraude\"}")
                .andExpect(status().isOk());
    }
}
