package com.darbikhir.community;

import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.support.TestImages;
import com.darbikhir.user.entity.UserStatus;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;

import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Content of the posts, feeds, search, saved posts, profiles, blocked members and notifications. */
class PostFeedIntegrationTests extends ApiIntegrationTest {

    private static final String UP = "{\"direction\": \"UP\"}";
    private static final String DOWN = "{\"direction\": \"DOWN\"}";

    private final Member author = member("Salma Idrissi", "OWNER");
    private final Member reader = member("Yassine Berrada");

    @BeforeEach
    void emptyCommunities() {
        jdbc.update("DELETE FROM posts");
        jdbc.update("DELETE FROM listings");
        jdbc.update("DELETE FROM community_members");
    }

    // --- Content of a post ---

    @Test
    void aPostHasATagALinkAndAListing() throws Exception {
        String listing = publishedListing(author);
        String id = idOf(create(author, "/communities/rabat/posts", """
                {"title": "Que pensez-vous de cette annonce ?", "body": "Le prix me semble élevé.",
                 "tag": "ADVICE", "linkUrl": "https://www.example.com/loyers?ville=rabat", "listingId": "%s"}
                """.formatted(listing)));
        read(VISITOR, "/posts/" + id)
                .andExpect(jsonPath("$.tag").value("ADVICE"))
                .andExpect(jsonPath("$.linkUrl").value("https://www.example.com/loyers?ville=rabat"))
                .andExpect(jsonPath("$.listing.id").value(listing))
                .andExpect(jsonPath("$.listing.available").value(true))
                .andExpect(jsonPath("$.listing.title").value("Appartement à Maârif"))
                .andExpect(jsonPath("$.listing.price").value(4500))
                .andExpect(jsonPath("$.listing.coverUrl").exists());

        // Once offline, the listing no longer shows anything, and the post stays.
        create(author, "/listings/" + listing + "/archive", null).andExpect(status().isOk());
        read(VISITOR, "/posts/" + id)
                .andExpect(jsonPath("$.listing.available").value(false))
                .andExpect(jsonPath("$.listing.title").doesNotExist());
        jdbc.update("DELETE FROM listings");
        read(VISITOR, "/posts/" + id).andExpect(jsonPath("$.listing").doesNotExist());
    }

    @Test
    void onlyAPublishedListingCanBeAttached() throws Exception {
        String draft = draftListing(author);
        for (String listing : new String[] {draft, UUID.randomUUID().toString()}) {
            create(author, "/communities/rabat/posts", """
                    {"title": "Mon annonce", "body": "Texte", "listingId": "%s"}""".formatted(listing))
                    .andExpect(status().isNotFound());
        }
    }

    @Test
    void dangerousLinksAreRefused() throws Exception {
        for (String link : new String[] {
                "javascript:alert(1)", "data:text/html,x", "ftp://example.com/a", "//example.com", "exemple",
                "https://banque.ma@pirate.example/"}) {
            create(author, "/communities/rabat/posts", """
                    {"title": "Un lien", "body": "Texte", "linkUrl": "%s"}""".formatted(link))
                    .andExpect(status().isBadRequest());
        }
    }

    @Test
    void invisibleCharactersAreRemoved() throws Exception {
        String id = idOf(create(author, "/communities/rabat/posts", """
                {"title": "Un\\u202E titre\\u200B  propre", "body": "Ligne 1\\n\\n\\n\\n\\nLigne\\u0000 2 <b>x</b>"}"""));
        read(VISITOR, "/posts/" + id)
                .andExpect(jsonPath("$.title").value("Un titre propre"))
                .andExpect(jsonPath("$.body").value("Ligne 1\n\nLigne 2 <b>x</b>"));
        create(author, "/communities/rabat/posts", """
                {"title": "Texte invisible", "body": "\\u200B\\u200B"}""").andExpect(status().isBadRequest());
    }

    @Test
    void imagesFollowTheVisibilityOfThePost() throws Exception {
        String id = post(author, "rabat", "Photos du quartier");
        String json = upload(author, "/posts/" + id + "/images", TestImages.png(120, 80))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.images", hasSize(1)))
                .andReturn().getResponse().getContentAsString();
        String url = JsonPath.<String>read(json, "$.images[0].url").substring(API.length());

        read(VISITOR, url).andExpect(status().isOk()).andExpect(content().contentType(MediaType.IMAGE_JPEG));
        upload(reader, "/posts/" + id + "/images", TestImages.png(10, 10)).andExpect(status().isNotFound());
        upload(VISITOR, "/posts/" + id + "/images", TestImages.png(10, 10)).andExpect(status().isUnauthorized());
        upload(author, "/posts/" + id + "/images", "<svg/>".getBytes()).andExpect(status().isBadRequest());
        remove(reader, url).andExpect(status().isNotFound());

        jdbc.update("UPDATE posts SET hidden_at = CURRENT_TIMESTAMP, hidden_reason = 'Non'");
        read(reader, url).andExpect(status().isNotFound());
        read(author, url).andExpect(status().isOk());
        jdbc.update("UPDATE posts SET hidden_at = NULL, hidden_reason = NULL");

        remove(author, url).andExpect(jsonPath("$.images", empty()));
        read(VISITOR, url).andExpect(status().isNotFound());
    }

    @Test
    void aPostHasSixImagesAtMost() throws Exception {
        String id = post(author, "rabat", "Photos du quartier");
        for (int i = 0; i < 6; i++) {
            upload(author, "/posts/" + id + "/images", TestImages.png(20, 20)).andExpect(status().isCreated());
        }
        upload(author, "/posts/" + id + "/images", TestImages.png(20, 20)).andExpect(status().is(422));
    }

    // --- Feeds ---

    @Test
    void homeOnlyShowsTheJoinedCommunities() throws Exception {
        post(author, "rabat", "À Rabat");
        post(author, "fes", "À Fès");
        read(VISITOR, "/posts/home").andExpect(status().isUnauthorized());
        read(reader, "/posts/home").andExpect(status().isOk()).andExpect(jsonPath("$.content", empty()));
        change(reader, "/communities/rabat/membership", null);
        read(reader, "/posts/home").andExpect(jsonPath("$.content[*].title", contains("À Rabat")));
        read(VISITOR, "/posts").andExpect(jsonPath("$.content[*].title", containsInAnyOrder("À Rabat", "À Fès")));
        setStatus(reader, UserStatus.SUSPENDED);
        read(reader, "/posts/home").andExpect(status().isForbidden());
    }

    @Test
    void postsAreSortedByHotNewestAndTop() throws Exception {
        String old = post(author, "rabat", "Ancien et aimé");
        String recent = post(author, "rabat", "Récent et ignoré");
        String fresh = post(author, "rabat", "Récent et aimé");
        writtenAgo(old, Duration.ofDays(10));
        writtenAgo(recent, Duration.ofMinutes(5));
        writtenAgo(fresh, Duration.ofHours(1));
        for (Member voter : new Member[] {reader, member("A"), member("B")}) {
            change(voter, "/posts/" + old + "/vote", UP).andExpect(status().isOk());
        }
        change(reader, "/posts/" + fresh + "/vote", UP);
        change(member("C"), "/posts/" + fresh + "/vote", UP);
        change(reader, "/posts/" + recent + "/vote", DOWN);
        change(reader, "/posts/" + recent + "/vote", UP);
        remove(reader, "/posts/" + recent + "/vote");

        String list = "/communities/rabat/posts?sort=";
        read(VISITOR, list + "HOT").andExpect(jsonPath("$.content[*].title",
                contains("Récent et aimé", "Récent et ignoré", "Ancien et aimé")));
        read(VISITOR, list + "NEWEST").andExpect(jsonPath("$.content[*].title",
                contains("Récent et ignoré", "Récent et aimé", "Ancien et aimé")));
        read(VISITOR, list + "TOP").andExpect(jsonPath("$.content[*].title",
                contains("Ancien et aimé", "Récent et aimé", "Récent et ignoré")));
        read(VISITOR, list + "TOP&period=WEEK").andExpect(jsonPath("$.content[*].title",
                contains("Récent et aimé", "Récent et ignoré")));
        read(VISITOR, list + "TOP&period=MONTH").andExpect(jsonPath("$.content", hasSize(3)));
        read(VISITOR, list + "TOP&period=DECADE").andExpect(status().isBadRequest());
    }

    @Test
    void pagesDoNotRepeatPosts() throws Exception {
        for (int i = 0; i < 5; i++) {
            post(author, "rabat", "Publication " + i);
        }
        read(VISITOR, "/posts?size=3").andExpect(jsonPath("$.content", hasSize(3)))
                .andExpect(jsonPath("$.last").value(false));
        read(VISITOR, "/posts?size=3&page=1").andExpect(jsonPath("$.content", hasSize(2)))
                .andExpect(jsonPath("$.last").value(true));
        read(VISITOR, "/posts?size=51").andExpect(status().isBadRequest());
    }

    @Test
    void searchReadsTitlesAndTextsWithoutAccents() throws Exception {
        create(author, "/communities/rabat/posts", """
                {"title": "Résidence étudiante", "body": "Près de l'université, 100% meublée.", "tag": "QUESTION"}""");
        post(author, "fes", "Autre chose");
        read(VISITOR, "/posts?q=ETUDIANTE universite").andExpect(jsonPath("$.content[*].title",
                contains("Résidence étudiante")));
        read(VISITOR, "/posts?q=100%").andExpect(jsonPath("$.content", hasSize(1)));
        read(VISITOR, "/posts?q=zzz").andExpect(jsonPath("$.content", empty()));
        read(VISITOR, "/posts?tag=QUESTION").andExpect(jsonPath("$.content", hasSize(1)));
        read(VISITOR, "/posts?tag=WARNING").andExpect(jsonPath("$.content", empty()));
    }

    @Test
    void hiddenAndSuspendedAuthorsAreMissingEverywhere() throws Exception {
        String id = post(author, "rabat", "À cacher");
        change(reader, "/communities/rabat/membership", null);
        change(reader, "/posts/" + id + "/saved", null).andExpect(status().isNoContent());
        setStatus(author, UserStatus.SUSPENDED);
        for (String path : new String[] {"/posts", "/posts/home", "/posts/saved", "/communities/rabat/posts"}) {
            read(reader, path).andExpect(status().isOk()).andExpect(jsonPath("$.content", empty()));
        }
        read(reader, "/members/" + userId(author)).andExpect(status().isNotFound());
        read(reader, "/members/" + userId(author) + "/posts").andExpect(status().isNotFound());
        read(reader, "/members/" + userId(author) + "/comments").andExpect(status().isNotFound());
    }

    // --- Saved posts ---

    @Test
    void savedPostsArePersonal() throws Exception {
        String id = post(author, "rabat", "À relire");
        change(reader, "/posts/" + id + "/saved", null).andExpect(status().isNoContent());
        change(reader, "/posts/" + id + "/saved", null).andExpect(status().isNoContent());
        read(reader, "/posts/saved").andExpect(jsonPath("$.content[*].title", contains("À relire")))
                .andExpect(jsonPath("$.content[0].saved").value(true));
        read(author, "/posts/saved").andExpect(jsonPath("$.content", empty()));
        read(author, "/posts/" + id).andExpect(jsonPath("$.saved").value(false));
        read(VISITOR, "/posts/saved").andExpect(status().isUnauthorized());
        change(VISITOR, "/posts/" + id + "/saved", null).andExpect(status().isUnauthorized());
        change(reader, "/posts/" + UUID.randomUUID() + "/saved", null).andExpect(status().isNotFound());
        remove(reader, "/posts/" + id + "/saved").andExpect(status().isNoContent());
        read(reader, "/posts/saved").andExpect(jsonPath("$.content", empty()));
    }

    // --- Votes ---

    @Test
    void theDatabaseKeepsOneVotePerMember() throws Exception {
        String id = post(author, "rabat", "Une question");
        change(reader, "/posts/" + id + "/vote", UP).andExpect(jsonPath("$.score").value(1));
        change(reader, "/posts/" + id + "/vote", DOWN).andExpect(jsonPath("$.score").value(-1));
        assertThatThrownBy(() -> jdbc.update(
                "INSERT INTO post_votes (user_id, post_id, direction) SELECT user_id, post_id, 1 FROM post_votes"))
                .isInstanceOf(DataIntegrityViolationException.class);
    }

    // --- Profiles ---

    @Test
    void aProfileShowsTheActivityAndTheKarma() throws Exception {
        String id = post(author, "rabat", "Une question");
        String comment = comment(author, id, "Un détail.", null);
        change(reader, "/posts/" + id + "/vote", UP);
        change(member("A"), "/posts/" + id + "/vote", UP);
        change(reader, "/comments/" + comment + "/vote", DOWN);

        String profile = "/members/" + userId(author);
        read(VISITOR, profile)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Salma Idrissi"))
                .andExpect(jsonPath("$.karma").value(1))
                .andExpect(jsonPath("$.postKarma").value(2))
                .andExpect(jsonPath("$.commentKarma").value(-1))
                .andExpect(jsonPath("$.postCount").value(1))
                .andExpect(jsonPath("$.email").doesNotExist())
                .andExpect(jsonPath("$.phone").doesNotExist());
        read(VISITOR, profile + "/posts").andExpect(jsonPath("$.content", hasSize(1)));
        read(VISITOR, profile + "/comments")
                .andExpect(jsonPath("$.content[0].body").value("Un détail."))
                .andExpect(jsonPath("$.content[0].postTitle").value("Une question"));
        read(VISITOR, "/members/" + UUID.randomUUID()).andExpect(status().isNotFound());
    }

    // --- Blocked members ---

    @Test
    void aBlockedMemberIsNoLongerReadNorAnswering() throws Exception {
        String theirs = post(author, "rabat", "Publication de Salma");
        String mine = post(reader, "rabat", "Publication de Yassine");
        String comment = comment(author, mine, "Un commentaire de Salma", null);
        comment(member("A"), mine, "Une réponse", comment);
        String block = "/members/" + userId(author) + "/block";

        change(VISITOR, block, null).andExpect(status().isUnauthorized());
        change(author, block, null).andExpect(status().is(422));
        change(reader, block, null).andExpect(status().isNoContent());
        change(reader, block, null).andExpect(status().isNoContent());

        read(reader, "/posts").andExpect(jsonPath("$.content[*].id", contains(mine)));
        read(author, "/posts").andExpect(jsonPath("$.content", hasSize(2)));
        read(reader, "/posts/" + mine + "/comments")
                .andExpect(jsonPath("$.content[0].removed").value(true))
                .andExpect(jsonPath("$.content[0].replies[0].body").value("Une réponse"));
        create(author, "/posts/" + mine + "/comments", "{\"body\": \"Encore\"}").andExpect(status().is(422));
        String answer = comment(reader, theirs, "Une remarque", null);
        create(author, "/posts/" + theirs + "/comments", """
                {"body": "Encore", "parentId": "%s"}""".formatted(answer)).andExpect(status().is(422));

        read(reader, "/members/blocked").andExpect(jsonPath("$.content[*].name", contains("Salma Idrissi")));
        read(author, "/members/blocked").andExpect(jsonPath("$.content", empty()));
        read(reader, "/members/" + userId(author)).andExpect(jsonPath("$.blocked").value(true));
        read(author, "/members/" + userId(reader)).andExpect(jsonPath("$.blocked").value(false));

        remove(reader, block).andExpect(status().isNoContent());
        read(reader, "/posts").andExpect(jsonPath("$.content", hasSize(2)));
    }

    // --- Notifications ---

    @Test
    void repliesAreNotifiedToTheMemberAnswered() throws Exception {
        String id = post(author, "rabat", "Une question");
        String comment = comment(reader, id, "Une réponse", null);
        comment(author, id, "Merci", comment);
        comment(author, id, "Un détail en plus", null);

        read(author, "/notifications")
                .andExpect(jsonPath("$.content", hasSize(1)))
                .andExpect(jsonPath("$.content[0].type").value("POST_REPLY"))
                .andExpect(jsonPath("$.content[0].actorName").value("Yassine Berrada"))
                .andExpect(jsonPath("$.content[0].postId").value(id));
        read(reader, "/notifications")
                .andExpect(jsonPath("$.content", hasSize(1)))
                .andExpect(jsonPath("$.content[0].type").value("COMMENT_REPLY"));
    }

    // --- Helpers ---

    private String post(Member member, String slug, String title) throws Exception {
        return idOf(create(member, "/communities/" + slug + "/posts",
                "{\"title\": \"%s\", \"body\": \"Un texte.\"}".formatted(title)));
    }

    private String comment(Member member, String postId, String body, String parentId) throws Exception {
        return idOf(create(member, "/posts/" + postId + "/comments", "{\"body\": \"%s\", \"parentId\": %s}"
                .formatted(body, parentId == null ? "null" : "\"" + parentId + "\"")));
    }

    private UUID userId(Member member) {
        return jdbc.queryForObject("SELECT id FROM users WHERE keycloak_id = ?", UUID.class, member.subject());
    }

    /** The rank is computed again by the next vote; here it is moved together with the date. */
    private void writtenAgo(String postId, Duration age) {
        Instant date = Instant.now().minus(age);
        jdbc.update("UPDATE posts SET created_at = ?, hot = ? WHERE id = ?",
                Timestamp.from(date), date.getEpochSecond() / 45_000.0, UUID.fromString(postId));
    }
}
