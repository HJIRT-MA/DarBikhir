package com.darbikhir.moderation;

import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.user.entity.UserStatus;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.test.web.servlet.ResultActions;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** What the moderators of a community can do, and what the other members cannot. */
class CommunityModerationIntegrationTests extends ApiIntegrationTest {

    private static final String REASON = "{\"reason\": \"Hors sujet\"}";
    private static final String C = "/communities/terrasses";

    private final Member moderator = member("Salma Idrissi");
    private final Member author = member("Yassine Berrada");
    private final Member other = member("Karim Alaoui");
    private final Member admin = member("Administratrice", "ADMIN");

    @BeforeEach
    void oneCommunity() throws Exception {
        jdbc.update("DELETE FROM posts");
        jdbc.update("DELETE FROM communities WHERE creator_id IS NOT NULL");
        create(moderator, "/communities", """
                {"kind": "THEME", "name": "Terrasses", "description": "Partager une terrasse."}""")
                .andExpect(status().isCreated());
    }

    /** The heart of the feature: no moderator route answers to anybody else. */
    @Test
    void otherMembersCannotModerate() throws Exception {
        String post = post(author, "terrasses");
        String comment = comment(author, post);
        report("POST", post, "SPAM");
        String report = firstReport(moderator);
        change(other, C + "/membership", null).andExpect(status().isOk());
        // Moderating one community gives no right in another one.
        Member elsewhere = member("Modérateur voisin");
        create(elsewhere, "/communities", """
                {"kind": "THEME", "name": "Jardins", "description": "Partager un jardin."}""")
                .andExpect(status().isCreated());
        read(other, "/users/me");
        Member suspended = member("Suspendu");
        read(suspended, "/users/me").andExpect(status().isOk());
        setStatus(suspended, UserStatus.SUSPENDED);

        for (Member member : List.of(VISITOR, other, author, elsewhere, suspended)) {
            int expected = member == VISITOR ? 401 : 403;
            List<ResultActions> calls = new ArrayList<>(List.of(
                    change(member, "/posts/" + post + "/pin", null),
                    remove(member, "/posts/" + post + "/pin"),
                    change(member, "/posts/" + post + "/lock", null),
                    remove(member, "/posts/" + post + "/lock"),
                    change(member, "/posts/" + post + "/removal", REASON),
                    change(member, "/comments/" + comment + "/removal", REASON),
                    read(member, C + "/removed/POST"),
                    create(member, C + "/removed/POST/" + post + "/restore", null),
                    read(member, C + "/reports"),
                    create(member, C + "/reports/" + report + "/decision", decision("HIDE")),
                    read(member, C + "/bans"),
                    change(member, C + "/bans/" + UUID.randomUUID(), REASON),
                    remove(member, C + "/bans/" + UUID.randomUUID()),
                    read(member, C + "/members"),
                    change(member, C + "/moderators/" + UUID.randomUUID(), null),
                    remove(member, C + "/moderators/" + UUID.randomUUID()),
                    change(member, C, "{\"description\": \"Autre description\"}")));
            for (ResultActions call : calls) {
                call.andExpect(status().is(expected));
            }
        }
        read(VISITOR, "/posts/" + post)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.pinned").value(false))
                .andExpect(jsonPath("$.locked").value(false));
    }

    @Test
    void pinnedPostsComeFirstAndAreLimitedToThree() throws Exception {
        String first = post(author, "terrasses");
        post(author, "terrasses");
        change(moderator, "/posts/" + first + "/pin", null).andExpect(status().isNoContent());
        for (String sort : List.of("HOT", "NEWEST", "TOP")) {
            read(VISITOR, C + "/posts?sort=" + sort).andExpect(jsonPath("$.content[0].id").value(first));
        }
        for (int i = 0; i < 2; i++) {
            change(moderator, "/posts/" + post(author, "terrasses") + "/pin", null)
                    .andExpect(status().isNoContent());
        }
        String fourth = post(author, "terrasses");
        change(moderator, "/posts/" + fourth + "/pin", null).andExpect(status().is(422));
        remove(moderator, "/posts/" + first + "/pin").andExpect(status().isNoContent());
        change(moderator, "/posts/" + fourth + "/pin", null).andExpect(status().isNoContent());
    }

    @Test
    void aLockedPostNoLongerTakesComments() throws Exception {
        String post = post(author, "terrasses");
        change(moderator, "/posts/" + post + "/lock", null).andExpect(status().isNoContent());
        create(other, "/posts/" + post + "/comments", "{\"body\": \"Trop tard\"}").andExpect(status().is(422));
        read(VISITOR, "/posts/" + post).andExpect(jsonPath("$.locked").value(true));
        remove(moderator, "/posts/" + post + "/lock").andExpect(status().isNoContent());
        comment(other, post);
    }

    @Test
    void aRemovedPostIsOnlyReadByItsAuthorAndCanBeRestored(CapturedOutput output) throws Exception {
        String post = post(author, "terrasses");
        change(moderator, "/posts/" + post + "/pin", null);
        report("POST", post, "SPAM");
        change(moderator, "/posts/" + post + "/removal", "{\"reason\": \" \"}").andExpect(status().isBadRequest());
        change(moderator, "/posts/" + post + "/removal", REASON).andExpect(status().isNoContent());

        read(other, "/posts/" + post).andExpect(status().isNotFound());
        read(author, "/posts/" + post)
                .andExpect(jsonPath("$.hiddenReason").value("Hors sujet"))
                .andExpect(jsonPath("$.pinned").value(false));
        read(author, "/notifications").andExpect(jsonPath("$.content[0].type").value("POST_HIDDEN"));
        read(moderator, C + "/reports").andExpect(jsonPath("$.content", empty()));
        read(moderator, C + "/removed/POST").andExpect(jsonPath("$.content[*].id", contains(post)));
        read(moderator, C + "/removed/LISTING").andExpect(status().isBadRequest());
        assertThat(output.getOut()).contains("SECURITY_AUDIT event=COMMUNITY_POST_REMOVED");

        create(moderator, C + "/removed/POST/" + post + "/restore", null).andExpect(status().isNoContent());
        read(other, "/posts/" + post).andExpect(status().isOk());
    }

    @Test
    void aRemovedCommentKeepsItsReplies() throws Exception {
        String post = post(author, "terrasses");
        String comment = comment(author, post);
        create(other, "/posts/" + post + "/comments", """
                {"body": "Une réponse", "parentId": "%s"}""".formatted(comment)).andExpect(status().isCreated());
        change(moderator, "/comments/" + comment + "/removal", REASON).andExpect(status().isNoContent());
        read(VISITOR, "/posts/" + post + "/comments")
                .andExpect(jsonPath("$.content[0].removed").value(true))
                .andExpect(jsonPath("$.content[0].replies[0].body").value("Une réponse"));
        create(moderator, C + "/removed/COMMENT/" + comment + "/restore", null).andExpect(status().isNoContent());
        read(VISITOR, "/posts/" + post + "/comments").andExpect(jsonPath("$.content[0].removed").value(false));
    }

    @Test
    void moderatorsSettleTheReportsOfTheirCommunityOnly() throws Exception {
        String post = post(author, "terrasses");
        String elsewhere = post(author, "rabat");
        report("POST", post, "SPAM");
        report("POST", elsewhere, "SPAM");
        report("COMMENT", comment(author, post), "OFFENSIVE");

        // The moderators are ordinary members: they do not learn who reported.
        read(moderator, C + "/reports")
                .andExpect(jsonPath("$.content", hasSize(2)))
                .andExpect(jsonPath("$.content[0].targetId").value(post))
                .andExpect(jsonPath("$.content[0].reporterName").doesNotExist());
        String foreign = JsonPath.<List<String>>read(body(read(admin, "/admin/reports")),
                "$.content[?(@.targetId == '" + elsewhere + "')].id").get(0);
        decide(moderator, foreign, "HIDE").andExpect(status().isNotFound());

        decide(moderator, firstReport(moderator), "DISMISS").andExpect(jsonPath("$.settledReports").value(1));
        read(VISITOR, "/posts/" + post).andExpect(status().isOk());
        decide(moderator, firstReport(moderator), "HIDE").andExpect(status().isOk());
        read(VISITOR, "/posts/" + post + "/comments").andExpect(jsonPath("$.content", empty()));
        read(moderator, C + "/reports").andExpect(jsonPath("$.content", empty()));
    }

    @Test
    void moderatorsCannotBuryAReportAboutThemselvesOrAboutFraud() throws Exception {
        String own = post(moderator, "terrasses");
        report("POST", own, "SPAM");
        decide(moderator, firstReport(moderator), "DISMISS").andExpect(status().is(422));
        remove(moderator, "/posts/" + own);

        String post = post(author, "terrasses");
        report("POST", post, "FRAUD");
        decide(moderator, firstReport(moderator), "DISMISS").andExpect(status().is(422));
        read(admin, "/admin/reports").andExpect(jsonPath("$.content", hasSize(1)));
        decide(moderator, firstReport(moderator), "HIDE").andExpect(status().isOk());
    }

    @Test
    void theDecisionOfAnAdministratorWins() throws Exception {
        String post = post(author, "terrasses");
        report("POST", post, "SPAM");
        String report = firstReport(moderator);
        create(admin, "/admin/reports/" + report + "/decision", decision("HIDE")).andExpect(status().isOk());
        read(moderator, C + "/removed/POST").andExpect(jsonPath("$.content", empty()));
        create(moderator, C + "/removed/POST/" + post + "/restore", null).andExpect(status().isNotFound());
    }

    @Test
    void administratorsModerateEveryCommunity() throws Exception {
        String post = post(author, "rabat");
        read(admin, "/posts/" + post).andExpect(jsonPath("$.canModerate").value(true));
        read(author, "/posts/" + post).andExpect(jsonPath("$.canModerate").value(false));
        change(admin, "/posts/" + post + "/lock", null).andExpect(status().isNoContent());
        read(admin, "/communities/rabat/reports").andExpect(status().isOk());
    }

    // --- Helpers ---

    private String post(Member member, String slug) throws Exception {
        return idOf(create(member, "/communities/" + slug + "/posts",
                "{\"title\": \"Une question\", \"body\": \"Un texte.\"}"));
    }

    private String comment(Member member, String postId) throws Exception {
        return idOf(create(member, "/posts/" + postId + "/comments", "{\"body\": \"Un commentaire\"}"));
    }

    private void report(String type, String id, String reason) throws Exception {
        create(other, "/reports", """
                {"targetType": "%s", "targetId": "%s", "reason": "%s"}""".formatted(type, id, reason))
                .andExpect(status().isCreated());
    }

    private String firstReport(Member member) throws Exception {
        return JsonPath.read(body(read(member, C + "/reports")), "$.content[0].id");
    }

    private static String body(ResultActions call) throws Exception {
        return call.andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
    }

    private ResultActions decide(Member member, String report, String action) throws Exception {
        return create(member, C + "/reports/" + report + "/decision", decision(action));
    }

    private static String decision(String action) {
        return "{\"action\": \"%s\", \"note\": \"Décision de test\"}".formatted(action);
    }
}
