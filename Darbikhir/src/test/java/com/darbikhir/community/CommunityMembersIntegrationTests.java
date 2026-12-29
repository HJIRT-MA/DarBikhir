package com.darbikhir.community;

import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.user.entity.UserStatus;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.ResultActions;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Creating, joining and managing communities. */
class CommunityMembersIntegrationTests extends ApiIntegrationTest {

    private static final String BAN = "{\"reason\": \"Publicité répétée\"}";

    private final Member creator = member("Salma Idrissi");
    private final Member other = member("Yassine Berrada");

    @BeforeEach
    void emptyCommunities() {
        jdbc.update("DELETE FROM posts");
        jdbc.update("DELETE FROM communities WHERE creator_id IS NOT NULL");
        jdbc.update("DELETE FROM community_members");
        jdbc.update("DELETE FROM community_bans");
    }

    // --- Creation ---

    @Test
    void theCreatorBecomesModerator() throws Exception {
        createCommunity(creator, "DISTRICT", "Bourgogne, Casablanca")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.slug").value("bourgogne-casablanca"))
                .andExpect(jsonPath("$.rules").value("Soyez courtois."))
                .andExpect(jsonPath("$.memberCount").value(1))
                .andExpect(jsonPath("$.joined").value(true))
                .andExpect(jsonPath("$.moderator").value(true));
        read(VISITOR, "/communities/bourgogne-casablanca")
                .andExpect(jsonPath("$.joined").value(false))
                .andExpect(jsonPath("$.moderator").value(false));
        read(VISITOR, "/communities/bourgogne-casablanca/moderators")
                .andExpect(jsonPath("$[*].name", contains("Salma Idrissi")));
    }

    @Test
    void aNameCanOnlyBeUsedOnce() throws Exception {
        createCommunity(creator, "CITY", "CASABLANCA !").andExpect(status().isConflict());
        createCommunity(creator, "DISTRICT", "Maarif  Casablanca").andExpect(status().isConflict());
        createCommunity(creator, "THEME", "Éviter les arnaques").andExpect(status().isConflict());
        createCommunity(creator, "THEME", "Déménagement et travaux").andExpect(status().isConflict());
    }

    @Test
    void theSameNameSentTwiceAtOnceCreatesOneCommunity() throws Exception {
        List<Callable<ResultActions>> calls = new ArrayList<>();
        for (Member member : List.of(creator, other)) {
            calls.add(() -> createCommunity(member, "THEME", "Animaux en location"));
        }
        assertThat(together(calls)).containsExactlyInAnyOrder(201, 409);
    }

    @Test
    void anArabicNameAndAReservedWordGetASafeAddress() throws Exception {
        createCommunity(creator, "DISTRICT", "حي الرياض")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.slug").value(startsWith("c-")));
        createCommunity(creator, "THEME", "Joined").andExpect(jsonPath("$.slug").value("joined-2"));
    }

    @Test
    void invalidCommunitiesAreRefused() throws Exception {
        createCommunity(VISITOR, "THEME", "Terrasses").andExpect(status().isUnauthorized());
        createCommunity(creator, "THEME", "ab").andExpect(status().isBadRequest());
        createCommunity(creator, "THEME", "?!?!?").andExpect(status().isBadRequest());
        createCommunity(creator, "PLANET", "Terrasses").andExpect(status().isBadRequest());
        read(creator, "/users/me").andExpect(status().isOk());
        setStatus(creator, UserStatus.SUSPENDED);
        createCommunity(creator, "THEME", "Terrasses").andExpect(status().isForbidden());
    }

    @Test
    void creationIsLimited() throws Exception {
        for (String name : List.of("Terrasses", "Jardins", "Garages")) {
            createCommunity(creator, "THEME", name).andExpect(status().isCreated());
        }
        createCommunity(creator, "THEME", "Balcons").andExpect(status().isTooManyRequests());
    }

    // --- Members ---

    @Test
    void membersJoinAndLeave() throws Exception {
        for (int i = 0; i < 2; i++) {
            change(other, "/communities/rabat/membership", null)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.joined").value(true))
                    .andExpect(jsonPath("$.moderator").value(false))
                    .andExpect(jsonPath("$.memberCount").value(1));
        }
        read(other, "/communities/joined").andExpect(jsonPath("$[*].slug", contains("rabat")));
        // The largest community comes first.
        read(VISITOR, "/communities").andExpect(jsonPath("$[0].slug").value("rabat"));

        remove(other, "/communities/rabat/membership")
                .andExpect(jsonPath("$.joined").value(false))
                .andExpect(jsonPath("$.memberCount").value(0));
        read(other, "/communities/joined").andExpect(jsonPath("$", empty()));
    }

    @Test
    void joiningNeedsAnActiveAccountAndAnExistingCommunity() throws Exception {
        change(VISITOR, "/communities/rabat/membership", null).andExpect(status().isUnauthorized());
        read(VISITOR, "/communities/joined").andExpect(status().isUnauthorized());
        change(other, "/communities/atlantis/membership", null).andExpect(status().isNotFound());
        idOf(other);
        setStatus(other, UserStatus.SUSPENDED);
        change(other, "/communities/rabat/membership", null).andExpect(status().isForbidden());
    }

    @Test
    void searchIgnoresAccentsAndPunctuation() throws Exception {
        read(VISITOR, "/communities?q=MAARIF").andExpect(jsonPath("$[*].slug", contains("maarif-casablanca")));
        read(VISITOR, "/communities?q=hay-hassani").andExpect(jsonPath("$", hasSize(1)));
        read(VISITOR, "/communities?q=zzz").andExpect(jsonPath("$", empty()));
    }

    // --- Moderators ---

    @Test
    void onlyModeratorsChangeTheRulesAndSeeTheMembers() throws Exception {
        createCommunity(creator, "THEME", "Terrasses");
        String update = "{\"description\": \"Partager une terrasse.\", \"rules\": \"Pas de bruit.\"}";
        change(other, "/communities/terrasses", update).andExpect(status().isForbidden());
        change(VISITOR, "/communities/terrasses", update).andExpect(status().isUnauthorized());
        read(other, "/communities/terrasses/members").andExpect(status().isForbidden());

        change(creator, "/communities/terrasses", update)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.rules").value("Pas de bruit."))
                .andExpect(jsonPath("$.name").value("Terrasses"));
        read(creator, "/communities/terrasses/members").andExpect(jsonPath("$.content", hasSize(1)));
    }

    @Test
    void moderatorsAreNamedAmongTheMembers() throws Exception {
        createCommunity(creator, "THEME", "Terrasses");
        String otherId = idOf(other);
        String creatorId = idOf(creator);
        change(creator, "/communities/terrasses/moderators/" + otherId, null).andExpect(status().is(422));
        change(other, "/communities/terrasses/membership", null).andExpect(status().isOk());
        change(other, "/communities/terrasses/moderators/" + otherId, null).andExpect(status().isForbidden());

        change(creator, "/communities/terrasses/moderators/" + otherId, null).andExpect(status().isNoContent());
        read(other, "/communities/terrasses").andExpect(jsonPath("$.moderator").value(true));
        // A named moderator cannot push out the creator, and the role stops at this community.
        remove(other, "/communities/terrasses/moderators/" + creatorId).andExpect(status().isForbidden());
        read(other, "/communities/rabat/members").andExpect(status().isForbidden());

        remove(creator, "/communities/terrasses/moderators/" + otherId).andExpect(status().isNoContent());
        read(other, "/communities/terrasses")
                .andExpect(jsonPath("$.moderator").value(false))
                .andExpect(jsonPath("$.joined").value(true));
    }

    // --- Bans ---

    @Test
    void aBannedMemberReadsButNoLongerTakesPart() throws Exception {
        createCommunity(creator, "THEME", "Terrasses");
        change(other, "/communities/terrasses/membership", null);
        String post = post(creator, "terrasses");
        String own = post(other, "terrasses");
        String comment = idOf(create(other, "/posts/" + post + "/comments", "{\"body\": \"Avant\"}"));
        String ban = "/communities/terrasses/bans/" + idOf(other);

        change(other, "/communities/terrasses/bans/" + idOf(creator), BAN).andExpect(status().isForbidden());
        change(creator, ban, "{\"reason\": \" \"}").andExpect(status().isBadRequest());
        change(creator, ban, BAN).andExpect(status().isNoContent());

        read(other, "/communities/terrasses")
                .andExpect(jsonPath("$.banned").value(true))
                .andExpect(jsonPath("$.joined").value(false));
        read(other, "/posts/" + post).andExpect(status().isOk());
        change(other, "/communities/terrasses/membership", null).andExpect(status().isForbidden());
        create(other, "/communities/terrasses/posts", postJson()).andExpect(status().isForbidden());
        change(other, "/posts/" + own, postJson()).andExpect(status().isForbidden());
        create(other, "/posts/" + post + "/comments", "{\"body\": \"Après\"}").andExpect(status().isForbidden());
        change(other, "/comments/" + comment, "{\"body\": \"Après\"}").andExpect(status().isForbidden());
        change(other, "/posts/" + post + "/vote", "{\"direction\": \"DOWN\"}").andExpect(status().isForbidden());
        // The other communities are not concerned.
        create(other, "/communities/rabat/posts", postJson()).andExpect(status().isCreated());

        read(other, "/communities/terrasses/bans").andExpect(status().isForbidden());
        read(creator, "/communities/terrasses/bans")
                .andExpect(jsonPath("$.content[0].reason").value("Publicité répétée"));
        remove(creator, ban).andExpect(status().isNoContent());
        change(other, "/communities/terrasses/membership", null).andExpect(status().isOk());
    }

    @Test
    void moderatorsAreNotBanned() throws Exception {
        createCommunity(creator, "THEME", "Terrasses");
        change(other, "/communities/terrasses/membership", null);
        change(creator, "/communities/terrasses/moderators/" + idOf(other), null);
        change(other, "/communities/terrasses/bans/" + idOf(creator), BAN).andExpect(status().is(422));
        change(creator, "/communities/terrasses/bans/" + idOf(creator), BAN).andExpect(status().is(422));
        change(creator, "/communities/terrasses/bans/" + UUID.randomUUID(), BAN).andExpect(status().isNotFound());
    }

    // --- Helpers ---

    private ResultActions createCommunity(Member member, String kind, String name) throws Exception {
        return create(member, "/communities", """
                {"kind": "%s", "name": "%s", "description": "Une communauté de test.", "rules": "Soyez courtois."}
                """.formatted(kind, name));
    }

    private String idOf(Member member) throws Exception {
        read(member, "/users/me").andExpect(status().isOk());
        return jdbc.queryForObject(
                "SELECT id FROM users WHERE keycloak_id = ?", UUID.class, member.subject()).toString();
    }

    private String post(Member member, String slug) throws Exception {
        return idOf(create(member, "/communities/" + slug + "/posts", postJson()));
    }

    private static String postJson() {
        return "{\"title\": \"Une question\", \"body\": \"Un texte.\"}";
    }
}
