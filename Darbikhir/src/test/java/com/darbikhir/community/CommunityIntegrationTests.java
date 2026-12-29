package com.darbikhir.community;

import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.user.entity.UserStatus;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.test.web.servlet.ResultActions;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasItems;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class CommunityIntegrationTests extends ApiIntegrationTest {

    private static final String UP = "{\"direction\": \"UP\"}";
    private static final String DOWN = "{\"direction\": \"DOWN\"}";

    private final Member author = member("Salma Idrissi");
    private final Member reader = member("Yassine Berrada");

    @BeforeEach
    void emptyCommunities() {
        jdbc.update("DELETE FROM posts");
    }

    // --- Reading and writing ---

    @Test
    void communitiesArePublic() throws Exception {
        read(VISITOR, "/communities")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].slug", hasItems(
                        "casablanca", "fes", "maarif-casablanca", "colocation", "etudiants",
                        "droits-et-contrats", "arnaques")))
                .andExpect(jsonPath("$[?(@.slug == 'fes')].name", contains("Fès")));
        read(VISITOR, "/communities/colocation").andExpect(jsonPath("$.kind").value("THEME"));
        read(VISITOR, "/communities/atlantis").andExpect(status().isNotFound());
        read(VISITOR, "/communities/atlantis/posts").andExpect(status().isNotFound());
    }

    @Test
    void memberWritesEditsAndDeletesAPost() throws Exception {
        String id = post(author, "Quel quartier choisir ?");
        read(VISITOR, "/posts/" + id)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.authorName").value("Salma Idrissi"))
                .andExpect(jsonPath("$.communityName").value("Casablanca"))
                .andExpect(jsonPath("$.editedAt").doesNotExist())
                .andExpect(jsonPath("$.hidden").value(false));

        change(author, "/posts/" + id, postJson("Quel quartier calme ?"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("Quel quartier calme ?"))
                .andExpect(jsonPath("$.editedAt").exists());

        comment(reader, id, "Essayez Oasis.", null);
        remove(author, "/posts/" + id).andExpect(status().isNoContent());
        read(author, "/posts/" + id).andExpect(status().isNotFound());
        assertThat(count("comments")).isZero();
    }

    @Test
    void visitorsReadButCannotWrite() throws Exception {
        String id = post(author, "Question sur le bail");
        String commentId = comment(reader, id, "Lisez l'article 3.", null);

        read(VISITOR, "/communities/casablanca/posts").andExpect(jsonPath("$.content", hasSize(1)));
        read(VISITOR, "/posts/" + id + "/comments").andExpect(jsonPath("$.content", hasSize(1)));

        for (ResultActions refused : List.of(
                create(VISITOR, "/communities/casablanca/posts", postJson("Bonjour à tous")),
                create(VISITOR, "/posts/" + id + "/comments", "{\"body\": \"Bonjour\"}"),
                change(VISITOR, "/posts/" + id, postJson("Bonjour à tous")),
                remove(VISITOR, "/posts/" + id),
                change(VISITOR, "/posts/" + id + "/vote", UP),
                change(VISITOR, "/comments/" + commentId, "{\"body\": \"Bonjour\"}"),
                remove(VISITOR, "/comments/" + commentId),
                change(VISITOR, "/comments/" + commentId + "/vote", UP))) {
            refused.andExpect(status().isUnauthorized());
        }
    }

    @Test
    void nobodyCanTouchSomeoneElsesContent() throws Exception {
        String id = post(author, "Mon retour d'expérience");
        String commentId = comment(author, id, "Une précision.", null);

        change(reader, "/posts/" + id, postJson("Titre détourné")).andExpect(status().isNotFound());
        remove(reader, "/posts/" + id).andExpect(status().isNotFound());
        change(reader, "/comments/" + commentId, "{\"body\": \"Détourné\"}").andExpect(status().isNotFound());
        remove(reader, "/comments/" + commentId).andExpect(status().isNotFound());

        read(VISITOR, "/posts/" + id).andExpect(jsonPath("$.title").value("Mon retour d'expérience"));
        read(VISITOR, "/posts/" + id + "/comments")
                .andExpect(jsonPath("$.content[0].body").value("Une précision."));
    }

    @Test
    void invalidContentIsRejected() throws Exception {
        create(author, "/communities/casablanca/posts", "{\"title\": \"abc\", \"body\": \"  \"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.details", hasSize(2)));
        create(author, "/communities/casablanca/posts", "{\"title\": \"Titre valide\", \"body\": \"%s\"}"
                .formatted("a".repeat(5001))).andExpect(status().isBadRequest());
        create(author, "/communities/atlantis/posts", postJson("Titre valide")).andExpect(status().isNotFound());

        String id = post(author, "Titre valide");
        create(author, "/posts/" + id + "/comments", "{\"body\": \"\"}").andExpect(status().isBadRequest());
        change(reader, "/posts/" + id + "/vote", "{}").andExpect(status().isBadRequest());
        change(reader, "/posts/" + id + "/vote", "{\"direction\": \"SIDEWAYS\"}").andExpect(status().isBadRequest());
        for (String query : List.of("size=500", "size=0", "page=-1", "sort=author.email")) {
            read(VISITOR, "/communities/casablanca/posts?" + query).andExpect(status().isBadRequest());
            read(VISITOR, "/posts/" + id + "/comments?" + query).andExpect(status().isBadRequest());
        }
    }

    // --- Comments ---

    @Test
    void repliesHaveSeveralLevelsAndStayInTheirPost() throws Exception {
        String id = post(author, "Avis sur Maârif ?");
        String other = post(author, "Avis sur Gauthier ?");
        String first = comment(reader, id, "Très vivant.", null);
        String reply = comment(author, id, "Merci !", first);

        String answer = comment(reader, id, "Et bien desservi.", reply);
        comment(author, id, "Bon à savoir.", answer);

        create(reader, "/posts/" + other + "/comments", commentJson("Mauvais fil", first))
                .andExpect(status().isNotFound());
        create(reader, "/posts/" + id + "/comments", commentJson("Fantôme", UUID.randomUUID().toString()))
                .andExpect(status().isNotFound());

        read(VISITOR, "/posts/" + id + "/comments")
                .andExpect(jsonPath("$.totalElements").value(1))
                .andExpect(jsonPath("$.content[0].body").value("Très vivant."))
                .andExpect(jsonPath("$.content[0].replies[*].body", contains("Merci !")))
                .andExpect(jsonPath("$.content[0].replies[0].replies[0].body").value("Et bien desservi."))
                .andExpect(jsonPath("$.content[0].replies[0].replies[0].replies[0].body").value("Bon à savoir."));
        read(VISITOR, "/posts/" + id).andExpect(jsonPath("$.commentCount").value(4));
    }

    @Test
    void repliesStopAtTheTenthLevel() throws Exception {
        String id = post(author, "Avis sur Maârif ?");
        String last = comment(reader, id, "Niveau 0", null);
        for (int level = 1; level <= 10; level++) {
            last = comment(reader, id, "Niveau " + level, last);
        }
        create(reader, "/posts/" + id + "/comments", commentJson("Niveau 11", last)).andExpect(status().is(422));
    }

    /** A removed comment stays as an empty place only while something below it can still be read. */
    @Test
    void aBranchWithNothingLeftToReadDisappears() throws Exception {
        String id = post(author, "Avis sur Maârif ?");
        String first = comment(reader, id, "Premier", null);
        String second = comment(author, id, "Deuxième", first);
        String third = comment(reader, id, "Troisième", second);

        remove(author, "/comments/" + second).andExpect(status().isNoContent());
        read(VISITOR, "/posts/" + id + "/comments")
                .andExpect(jsonPath("$.content[0].replies[0].removed").value(true))
                .andExpect(jsonPath("$.content[0].replies[0].replies[0].body").value("Troisième"));

        remove(reader, "/comments/" + third).andExpect(status().isNoContent());
        read(VISITOR, "/posts/" + id + "/comments")
                .andExpect(jsonPath("$.content[0].body").value("Premier"))
                .andExpect(jsonPath("$.content[0].replies", empty()));
    }

    @Test
    void deletingACommentKeepsTheRepliesOfOthers() throws Exception {
        String id = post(author, "Avis sur Maârif ?");
        String first = comment(reader, id, "Texte à effacer", null);
        String reply = comment(author, id, "Merci !", first);

        remove(reader, "/comments/" + first).andExpect(status().isNoContent());
        read(reader, "/posts/" + id + "/comments")
                .andExpect(jsonPath("$.content[0].removed").value(true))
                .andExpect(jsonPath("$.content[0].authorName").doesNotExist())
                .andExpect(jsonPath("$.content[0].replies", hasSize(1)))
                .andExpect(content().string(not(containsString("Texte à effacer"))));
        // The text is really erased, not only hidden by the API.
        assertThat(jdbc.queryForObject("SELECT COUNT(*) FROM comments WHERE body LIKE '%effacer%'", Integer.class))
                .isZero();
        change(reader, "/comments/" + first, "{\"body\": \"Retour\"}").andExpect(status().isNotFound());
        change(author, "/comments/" + first + "/vote", UP).andExpect(status().isNotFound());

        // Without any reply left, the placeholder disappears too.
        remove(author, "/comments/" + reply).andExpect(status().isNoContent());
        read(VISITOR, "/posts/" + id + "/comments").andExpect(jsonPath("$.content", empty()));
    }

    // --- Votes ---

    @Test
    void aMemberHasOneVoteThatCanChangeOrBeCancelled() throws Exception {
        String id = post(author, "Une publication utile");
        String commentId = comment(author, id, "Un commentaire utile", null);

        for (String target : List.of("/posts/" + id, "/comments/" + commentId)) {
            for (int i = 0; i < 2; i++) {
                change(reader, target + "/vote", UP)
                        .andExpect(status().isOk())
                        .andExpect(jsonPath("$.score").value(1))
                        .andExpect(jsonPath("$.myVote").value(1));
            }
            change(reader, target + "/vote", DOWN).andExpect(jsonPath("$.score").value(-1));
            change(member("Karim"), target + "/vote", DOWN).andExpect(jsonPath("$.score").value(-2));
            for (int i = 0; i < 2; i++) {
                remove(reader, target + "/vote")
                        .andExpect(status().isOk())
                        .andExpect(jsonPath("$.score").value(-1))
                        .andExpect(jsonPath("$.myVote").value(0));
            }
            change(author, target + "/vote", UP).andExpect(status().is(422));
        }

        change(reader, "/posts/" + id + "/vote", UP);
        read(reader, "/posts/" + id).andExpect(jsonPath("$.myVote").value(1)).andExpect(jsonPath("$.score").value(0));
        read(VISITOR, "/posts/" + id).andExpect(jsonPath("$.myVote").value(0));
    }

    @Test
    void votesFromTwoDevicesAtOnceCountOnce() throws Exception {
        for (int round = 0; round < 5; round++) {
            String id = post(member("Auteur"), "Publication disputée");
            Member voter = member("Votant");
            // The account exists before the race: only the votes are tested here.
            read(voter, "/users/me").andExpect(status().isOk());
            List<Callable<ResultActions>> calls = new ArrayList<>();
            for (int device = 0; device < 6; device++) {
                calls.add(() -> change(voter, "/posts/" + id + "/vote", UP));
            }
            assertThat(together(calls)).containsOnly(200);
            read(VISITOR, "/posts/" + id).andExpect(jsonPath("$.score").value(1));
            assertThat(count("post_votes")).isEqualTo(1);
            jdbc.update("DELETE FROM posts");
        }
    }

    @Test
    void simultaneousVotesOfDifferentMembersAreAllCounted() throws Exception {
        String id = post(author, "Publication populaire");
        String commentId = comment(author, id, "Commentaire populaire", null);
        for (String target : List.of("/posts/" + id, "/comments/" + commentId)) {
            List<Callable<ResultActions>> calls = new ArrayList<>();
            for (int i = 0; i < 8; i++) {
                Member voter = member("Votant " + i);
                calls.add(() -> change(voter, target + "/vote", UP));
            }
            assertThat(together(calls)).containsOnly(200);
        }
        read(VISITOR, "/posts/" + id).andExpect(jsonPath("$.score").value(8));
        read(VISITOR, "/posts/" + id + "/comments").andExpect(jsonPath("$.content[0].score").value(8));
    }

    // --- Lists ---

    @Test
    void postsAreSortedByDateOrScoreAndPagedWithoutDuplicates() throws Exception {
        String first = post(author, "Première publication");
        String second = post(author, "Deuxième publication");
        String third = post(author, "Troisième publication");
        writeOneMinuteApart("posts", first, second, third);
        create(author, "/communities/rabat/posts", postJson("Dans une autre ville")).andExpect(status().isCreated());
        change(reader, "/posts/" + first + "/vote", UP);
        change(reader, "/posts/" + third + "/vote", DOWN);

        read(VISITOR, "/communities/casablanca/posts")
                .andExpect(jsonPath("$.content[*].id", contains(third, second, first)));
        read(VISITOR, "/communities/casablanca/posts?sort=TOP")
                .andExpect(jsonPath("$.content[*].id", contains(first, second, third)));
        read(VISITOR, "/communities/casablanca/posts?size=2")
                .andExpect(jsonPath("$.content[*].id", contains(third, second)))
                .andExpect(jsonPath("$.last").value(false));
        read(VISITOR, "/communities/casablanca/posts?size=2&page=1")
                .andExpect(jsonPath("$.content[*].id", contains(first)))
                .andExpect(jsonPath("$.last").value(true));
    }

    @Test
    void commentsAreSortedByDateOrScore() throws Exception {
        String id = post(author, "Vos conseils ?");
        String first = comment(author, id, "Premier", null);
        String second = comment(author, id, "Second", null);
        writeOneMinuteApart("comments", first, second);
        change(reader, "/comments/" + first + "/vote", UP);

        read(VISITOR, "/posts/" + id + "/comments")
                .andExpect(jsonPath("$.content[*].id", contains(second, first)));
        read(reader, "/posts/" + id + "/comments?sort=TOP")
                .andExpect(jsonPath("$.content[*].id", contains(first, second)))
                .andExpect(jsonPath("$.content[*].myVote", contains(1, 0)));
    }

    // --- Suspension and limits ---

    @Test
    void contentOfASuspendedMemberDisappearsAndComesBack() throws Exception {
        String suspendedPost = post(reader, "Publication du suspendu");
        String id = post(author, "Publication active");
        String commentId = comment(reader, id, "Commentaire du suspendu", null);
        comment(author, id, "Réponse conservée", commentId);
        setStatus(reader, UserStatus.SUSPENDED);

        read(VISITOR, "/communities/casablanca/posts").andExpect(jsonPath("$.content[*].id", contains(id)));
        read(VISITOR, "/posts/" + suspendedPost).andExpect(status().isNotFound());
        read(VISITOR, "/posts/" + suspendedPost + "/comments").andExpect(status().isNotFound());
        read(VISITOR, "/posts/" + id + "/comments")
                .andExpect(jsonPath("$.content[0].removed").value(true))
                .andExpect(jsonPath("$.content[0].replies", hasSize(1)))
                .andExpect(content().string(not(containsString("du suspendu"))));
        read(VISITOR, "/posts/" + id).andExpect(jsonPath("$.commentCount").value(1));
        create(author, "/posts/" + suspendedPost + "/comments", commentJson("Bonjour", null))
                .andExpect(status().isNotFound());

        create(reader, "/communities/casablanca/posts", postJson("Je reviens")).andExpect(status().isForbidden());
        create(reader, "/posts/" + id + "/comments", commentJson("Je reviens", null)).andExpect(status().isForbidden());
        change(reader, "/posts/" + id + "/vote", UP).andExpect(status().isForbidden());

        setStatus(reader, UserStatus.ACTIVE);
        read(VISITOR, "/posts/" + suspendedPost).andExpect(status().isOk());
    }

    @Test
    void membersCannotFloodACommunity(CapturedOutput output) throws Exception {
        for (int i = 0; i < 5; i++) {
            String id = post(author, "Publication numéro " + i);
            // Deleting does not give a new try.
            remove(author, "/posts/" + id).andExpect(status().isNoContent());
        }
        create(author, "/communities/casablanca/posts", postJson("Une de trop"))
                .andExpect(status().isTooManyRequests())
                .andExpect(jsonPath("$.error").value("TOO_MANY_REQUESTS"));
        assertThat(output.getOut()).contains("SECURITY_AUDIT event=RATE_LIMITED").contains("action=POST");

        String id = post(reader, "Un autre membre écrit");
        for (int i = 0; i < 30; i++) {
            comment(author, id, "Commentaire " + i, null);
        }
        create(author, "/posts/" + id + "/comments", commentJson("Un de trop", null))
                .andExpect(status().isTooManyRequests());
    }

    // --- Helpers ---

    private String post(Member member, String title) throws Exception {
        return idOf(create(member, "/communities/casablanca/posts", postJson(title)));
    }

    private String comment(Member member, String postId, String body, String parentId) throws Exception {
        return idOf(create(member, "/posts/" + postId + "/comments", commentJson(body, parentId)));
    }

    private static String postJson(String title) {
        return "{\"title\": \"%s\", \"body\": \"Je cherche des avis avant de signer.\"}".formatted(title);
    }

    private static String commentJson(String body, String parentId) {
        return "{\"body\": \"%s\", \"parentId\": %s}"
                .formatted(body, parentId == null ? "null" : "\"" + parentId + "\"");
    }

    /** The clock of Windows can give the same time to two rows written in a row, so the dates are set. */
    private void writeOneMinuteApart(String table, String... ids) {
        Instant start = Instant.parse("2027-01-18T10:00:00Z");
        for (int i = 0; i < ids.length; i++) {
            jdbc.update("UPDATE " + table + " SET created_at = ? WHERE id = ?",
                    Timestamp.from(start.plusSeconds(60L * i)), UUID.fromString(ids[i]));
        }
    }

    private int count(String table) {
        return jdbc.queryForObject("SELECT COUNT(*) FROM " + table, Integer.class);
    }
}
