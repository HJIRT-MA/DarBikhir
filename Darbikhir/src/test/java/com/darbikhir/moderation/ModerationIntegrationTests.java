package com.darbikhir.moderation;

import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.support.TestImages;
import com.darbikhir.user.entity.UserStatus;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.ResultActions;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class ModerationIntegrationTests extends ApiIntegrationTest {

    private static final String UP = "{\"direction\": \"UP\"}";

    private final Member author = member("Salma Idrissi", "OWNER");
    private final Member reporter = member("Yassine Berrada");
    private final Member admin = member("Modératrice", "ADMIN");

    @BeforeEach
    void emptyContent() {
        jdbc.update("DELETE FROM posts");
        jdbc.update("DELETE FROM listings");
    }

    // --- Reporting ---

    @Test
    void membersReportPostsCommentsAndListings(CapturedOutput output) throws Exception {
        String post = post(author, "Virement avant la visite");
        String comment = comment(author, post, "Payez d'avance, texte privé.", null);
        String listing = publishedListing();

        report(reporter, "POST", post).andExpect(status().isCreated());
        report(reporter, "COMMENT", comment).andExpect(status().isCreated());
        report(reporter, "LISTING", listing).andExpect(status().isCreated());

        read(admin, "/admin/reports")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content", hasSize(3)))
                .andExpect(jsonPath("$.content[?(@.targetType == 'COMMENT')].targetText",
                        contains("Payez d'avance, texte privé.")))
                .andExpect(jsonPath("$.content[?(@.targetType == 'LISTING')].targetTitle",
                        contains("Appartement à Maârif")))
                .andExpect(jsonPath("$.content[0].reporterName").value("Yassine Berrada"))
                .andExpect(jsonPath("$.content[0].targetAuthorName").value("Salma Idrissi"));
        assertThat(output.getOut())
                .contains("SECURITY_AUDIT event=CONTENT_REPORTED")
                .contains("targetType=LISTING targetId=" + listing)
                .doesNotContain("texte privé");
    }

    @Test
    void invalidReportsAreRefused() throws Exception {
        String post = post(author, "Une publication");
        create(VISITOR, "/reports", reportJson("POST", post, "SPAM", null)).andExpect(status().isUnauthorized());
        report(author, "POST", post).andExpect(status().is(422));
        report(author, "LISTING", publishedListing()).andExpect(status().is(422));
        report(author, "COMMENT", comment(author, post, "À moi", null)).andExpect(status().is(422));

        report(reporter, "POST", UUID.randomUUID().toString()).andExpect(status().isNotFound());
        // The type must match the content, and a draft must not be discovered through a report.
        report(reporter, "COMMENT", post).andExpect(status().isNotFound());
        report(reporter, "LISTING", draftListing()).andExpect(status().isNotFound());

        create(reporter, "/reports", reportJson("POST", post, "OTHER", " ")).andExpect(status().isBadRequest());
        create(reporter, "/reports", reportJson("POST", post, "BORING", null)).andExpect(status().isBadRequest());
        create(reporter, "/reports", "{}").andExpect(status().isBadRequest());
        read(admin, "/admin/reports").andExpect(jsonPath("$.content", empty()));
        create(reporter, "/reports", reportJson("POST", post, "OTHER", "Hors sujet")).andExpect(status().isCreated());
    }

    @Test
    void suspendedAccountsCannotReport() throws Exception {
        String post = post(author, "Une publication");
        read(reporter, "/users/me").andExpect(status().isOk());
        setStatus(reporter, UserStatus.SUSPENDED);

        report(reporter, "POST", post)
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error").value("ACCOUNT_SUSPENDED"));
        read(admin, "/admin/reports").andExpect(jsonPath("$.content", empty()));
    }

    @Test
    void oneOpenReportPerMemberAndContent() throws Exception {
        String post = post(author, "Une publication");
        String id = idOf(report(reporter, "POST", post));
        report(reporter, "POST", post).andExpect(status().isConflict());
        report(member("Karim"), "POST", post).andExpect(status().isCreated());

        // Once the report is settled, the member may report the content again.
        decide(admin, id, "DISMISS", "Contenu acceptable").andExpect(status().isOk());
        report(reporter, "POST", post).andExpect(status().isCreated());
    }

    @Test
    void sameReportSentTwiceAtOnceIsKeptOnce() throws Exception {
        for (int round = 0; round < 5; round++) {
            String post = post(member("Auteur"), "Une publication");
            Member hurried = member("Pressé");
            read(hurried, "/users/me").andExpect(status().isOk());
            List<Callable<ResultActions>> calls = new ArrayList<>();
            for (int i = 0; i < 4; i++) {
                calls.add(() -> report(hurried, "POST", post));
            }
            assertThat(together(calls)).containsOnlyOnce(201).containsOnly(201, 409);
            jdbc.update("DELETE FROM posts");
        }
    }

    @Test
    void membersCannotFloodTheModerators() throws Exception {
        List<String> posts = new ArrayList<>();
        for (int i = 0; i < 11; i++) {
            posts.add(post(member("Auteur " + i), "Publication numéro " + i));
        }
        for (String post : posts.subList(0, 10)) {
            report(reporter, "POST", post).andExpect(status().isCreated());
        }
        report(reporter, "POST", posts.get(10)).andExpect(status().isTooManyRequests());
    }

    // --- Decisions ---

    @Test
    void onlyAdminsModerate() throws Exception {
        String id = idOf(report(reporter, "POST", post(author, "Une publication")));
        for (Member member : List.of(author, reporter, member("Agent", "SEMSAR"))) {
            read(member, "/admin/reports").andExpect(status().isForbidden());
            decide(member, id, "HIDE", "Je me venge").andExpect(status().isForbidden());
        }
        read(VISITOR, "/admin/reports").andExpect(status().isUnauthorized());
        decide(VISITOR, id, "HIDE", "Je me venge").andExpect(status().isUnauthorized());

        read(admin, "/users/me").andExpect(status().isOk());
        setStatus(admin, UserStatus.SUSPENDED);
        decide(admin, id, "HIDE", "Compte suspendu").andExpect(status().isForbidden());
    }

    @Test
    void aDecisionNeedsAWrittenReason() throws Exception {
        String id = idOf(report(reporter, "POST", post(author, "Une publication")));
        decide(admin, id, "HIDE", "  ").andExpect(status().isBadRequest());
        create(admin, "/admin/reports/" + id + "/decision", "{\"note\": \"Sans action\"}")
                .andExpect(status().isBadRequest());
        decide(admin, UUID.randomUUID().toString(), "HIDE", "Inconnu").andExpect(status().isNotFound());
        read(admin, "/admin/reports").andExpect(jsonPath("$.content", hasSize(1)));
    }

    @Test
    void dismissedContentStaysOnline(CapturedOutput output) throws Exception {
        String post = post(author, "Une publication correcte");
        String id = idOf(report(reporter, "POST", post));
        report(member("Karim"), "POST", post).andExpect(status().isCreated());

        decide(admin, id, "DISMISS", "Rien à signaler").andExpect(jsonPath("$.settledReports").value(2));
        read(admin, "/admin/reports").andExpect(jsonPath("$.content", empty()));
        read(VISITOR, "/posts/" + post).andExpect(status().isOk());
        assertThat(output.getOut())
                .contains("SECURITY_AUDIT event=REPORT_DISMISSED")
                .contains("targetId=" + post + " settledReports=2")
                .doesNotContain("Rien à signaler");
        assertThat(jdbc.queryForObject(
                "SELECT COUNT(*) FROM reports WHERE status = 'DISMISSED' AND decision_note = 'Rien à signaler'"
                        + " AND decided_by IS NOT NULL", Integer.class)).isEqualTo(2);
    }

    @Test
    void hiddenPostIsOnlySeenByItsAuthorWithTheReason(CapturedOutput output) throws Exception {
        String post = post(author, "Contenu frauduleux");
        String comment = comment(reporter, post, "Attention !", null);
        String id = idOf(report(reporter, "POST", post));
        decide(admin, id, "HIDE", "Demande d'argent avant la visite").andExpect(status().isOk());

        for (Member member : List.of(VISITOR, reporter, admin)) {
            read(member, "/posts/" + post).andExpect(status().isNotFound());
            read(member, "/posts/" + post + "/comments").andExpect(status().isNotFound());
            read(member, "/communities/casablanca/posts").andExpect(jsonPath("$.content", empty()));
        }
        change(reporter, "/posts/" + post + "/vote", UP).andExpect(status().isNotFound());
        change(admin, "/comments/" + comment + "/vote", UP).andExpect(status().isNotFound());
        create(reporter, "/posts/" + post + "/comments", "{\"body\": \"Encore\"}").andExpect(status().isNotFound());
        report(member("Karim"), "POST", post).andExpect(status().isNotFound());

        read(author, "/posts/" + post)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.hidden").value(true))
                .andExpect(jsonPath("$.hiddenReason").value("Demande d'argent avant la visite"));
        read(author, "/communities/casablanca/posts").andExpect(jsonPath("$.content[0].hidden").value(true));
        change(author, "/posts/" + post, postJson("Titre innocent")).andExpect(status().is(422));
        create(author, "/posts/" + post + "/comments", "{\"body\": \"Encore\"}").andExpect(status().is(422));
        assertThat(output.getOut()).contains("SECURITY_AUDIT event=CONTENT_HIDDEN");

        remove(author, "/posts/" + post).andExpect(status().isNoContent());
    }

    @Test
    void hiddenCommentLeavesTheRepliesReadable() throws Exception {
        String post = post(reporter, "Une question");
        String comment = comment(author, post, "Propos insultants", null);
        comment(reporter, post, "Restons courtois.", comment);
        String id = idOf(report(reporter, "COMMENT", comment));
        decide(admin, id, "HIDE", "Insultes").andExpect(status().isOk());

        read(VISITOR, "/posts/" + post + "/comments")
                .andExpect(jsonPath("$.content[0].removed").value(true))
                .andExpect(jsonPath("$.content[0].hidden").value(false))
                .andExpect(jsonPath("$.content[0].replies[0].body").value("Restons courtois."))
                .andExpect(content().string(not(containsString("nsult"))));
        read(VISITOR, "/posts/" + post).andExpect(jsonPath("$.commentCount").value(1));
        read(author, "/posts/" + post + "/comments")
                .andExpect(jsonPath("$.content[0].body").value("Propos insultants"))
                .andExpect(jsonPath("$.content[0].hiddenReason").value("Insultes"));
        change(author, "/comments/" + comment, "{\"body\": \"Propos aimables\"}").andExpect(status().is(422));
    }

    @Test
    void hiddenListingLeavesTheSearchAndCannotBePublishedAgain() throws Exception {
        String listing = publishedListing();
        change(reporter, "/listings/" + listing + "/favorite", null).andExpect(status().isNoContent());
        String id = idOf(report(reporter, "LISTING", listing));
        decide(admin, id, "HIDE", "Photos volées").andExpect(status().isOk());

        read(VISITOR, "/listings").andExpect(jsonPath("$.content", empty()));
        read(reporter, "/listings/favorites").andExpect(jsonPath("$.content", empty()));
        for (Member member : List.of(VISITOR, reporter)) {
            read(member, "/listings/" + listing).andExpect(status().isNotFound());
        }
        String own = read(author, "/listings/" + listing)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.hidden").value(true))
                .andExpect(jsonPath("$.hiddenReason").value("Photos volées"))
                .andReturn().getResponse().getContentAsString();
        String photo = JsonPath.<String>read(own, "$.images[0].url").replace(API, "");
        read(VISITOR, photo).andExpect(status().isNotFound());

        // Neither publishing, nor archiving first, nor editing brings it back.
        create(author, "/listings/" + listing + "/publish", null).andExpect(status().is(422));
        create(author, "/listings/" + listing + "/archive", null).andExpect(status().isOk());
        create(author, "/listings/" + listing + "/publish", null).andExpect(status().is(422));
        change(author, "/listings/" + listing, listingJson()).andExpect(status().isOk());
        read(VISITOR, "/listings/" + listing).andExpect(status().isNotFound());
    }

    @Test
    void twoModeratorsAtOnceMakeOneDecision() throws Exception {
        Member otherAdmin = member("Autre modérateur", "ADMIN");
        read(admin, "/users/me").andExpect(status().isOk());
        read(otherAdmin, "/users/me").andExpect(status().isOk());
        for (int round = 0; round < 5; round++) {
            String post = post(member("Auteur"), "Publication disputée");
            String id = idOf(report(member("Témoin"), "POST", post));
            List<Integer> statuses = together(List.of(
                    () -> decide(admin, id, "HIDE", "Fraude"),
                    () -> decide(otherAdmin, id, "DISMISS", "Correct")));
            assertThat(statuses).containsExactlyInAnyOrder(200, 409);
            boolean hidden = statuses.getFirst() == 200;
            read(VISITOR, "/posts/" + post).andExpect(status().is(hidden ? 404 : 200));
            decide(admin, id, "HIDE", "Trop tard").andExpect(status().isConflict());
        }
    }

    @Test
    void contentDeletedByItsAuthorLeavesTheQueue() throws Exception {
        String post = post(author, "Une publication");
        String comment = comment(author, post, "Un commentaire", null);
        comment(reporter, post, "Une réponse", comment);
        report(reporter, "COMMENT", comment).andExpect(status().isCreated());
        String deletedPost = post(author, "Supprimée ensuite");
        report(reporter, "POST", deletedPost).andExpect(status().isCreated());

        remove(author, "/comments/" + comment).andExpect(status().isNoContent());
        remove(author, "/posts/" + deletedPost).andExpect(status().isNoContent());
        read(admin, "/admin/reports")
                .andExpect(jsonPath("$.content", empty()))
                .andExpect(jsonPath("$.totalElements").value(0));
    }

    // --- Helpers ---

    private ResultActions report(Member member, String type, String targetId) throws Exception {
        return create(member, "/reports", reportJson(type, targetId, "FRAUD", null));
    }

    private ResultActions decide(Member member, String reportId, String action, String note) throws Exception {
        return create(member, "/admin/reports/" + reportId + "/decision",
                "{\"action\": \"%s\", \"note\": \"%s\"}".formatted(action, note));
    }

    private static String reportJson(String type, String targetId, String reason, String details) {
        return "{\"targetType\": \"%s\", \"targetId\": \"%s\", \"reason\": \"%s\", \"details\": %s}"
                .formatted(type, targetId, reason, details == null ? "null" : "\"" + details + "\"");
    }

    private String post(Member member, String title) throws Exception {
        return idOf(create(member, "/communities/casablanca/posts", postJson(title)));
    }

    private static String postJson(String title) {
        return "{\"title\": \"%s\", \"body\": \"Texte de la publication.\"}".formatted(title);
    }

    private String comment(Member member, String postId, String body, String parentId) throws Exception {
        return idOf(create(member, "/posts/" + postId + "/comments", "{\"body\": \"%s\", \"parentId\": %s}"
                .formatted(body, parentId == null ? "null" : "\"" + parentId + "\"")));
    }

    private String draftListing() throws Exception {
        return idOf(create(author, "/listings", listingJson()));
    }

    private String publishedListing() throws Exception {
        String id = draftListing();
        MockMultipartFile photo = new MockMultipartFile("file", "photo.png", "image/png", TestImages.png(120, 80));
        mockMvc.perform(multipart(API + "/listings/" + id + "/images").file(photo)
                .header("Authorization", author.token())).andExpect(status().isCreated());
        create(author, "/listings/" + id + "/publish", null).andExpect(status().isOk());
        return id;
    }

    private static String listingJson() {
        return """
                {"title": "Appartement à Maârif", "description": "Proche du tramway et des commerces.",
                 "city": "Casablanca", "district": "Maârif", "price": 4500, "propertyType": "APARTMENT",
                 "rentalType": "LONG_TERM", "bedrooms": 2, "bathrooms": 1, "area": 80, "furnished": false}
                """;
    }
}
