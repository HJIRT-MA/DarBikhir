package com.darbikhir.pro;

import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.user.entity.UserStatus;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class ProfessionalProfileIntegrationTests extends ApiIntegrationTest {

    private static final String PROFILE = """
            {"agencyName": " Alaoui Immobilier ", "activityZone": "Casablanca : Maârif, Gauthier",
             "presentation": "Dix ans d'expérience."}
            """;

    private final Member semsar = member("Hicham Alaoui");
    private final Member admin = member("Modératrice", "ADMIN");

    @Test
    void aVerifiedSemsarHasAPublicPageWithoutContactDetails() throws Exception {
        String application = verifiedSemsar(semsar, admin);
        String page = "/semsars/" + userId(semsar);
        read(VISITOR, page)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.fullName").value("Hicham Alaoui"))
                .andExpect(jsonPath("$.presentation").value(nullValue()));

        change(semsar, "/semsars/me", PROFILE)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.agencyName").value("Alaoui Immobilier"))
                .andExpect(jsonPath("$.published").value(true));
        String listing = publishedListing(semsar);
        draftListing(semsar);
        read(VISITOR, page)
                .andExpect(jsonPath("$.activityZone").value("Casablanca : Maârif, Gauthier"))
                .andExpect(jsonPath("$.proofType").value("TRADE_REGISTER"))
                .andExpect(jsonPath("$.verifiedAt").isNotEmpty())
                .andExpect(jsonPath("$.publishedListings").value(1))
                .andExpect(content().string(not(containsString("@darbikhir.ma"))));
        read(VISITOR, "/listings/" + listing).andExpect(jsonPath("$.ownerVerified").value(true));

        setStatus(semsar, UserStatus.SUSPENDED);
        read(VISITOR, page).andExpect(status().isNotFound());
        read(semsar, "/semsars/me").andExpect(status().isForbidden());
        setStatus(semsar, UserStatus.ACTIVE);

        create(admin, "/admin/semsar-applications/" + application + "/revocation", "{\"reason\": \"Fin\"}")
                .andExpect(status().isOk());
        read(VISITOR, page).andExpect(status().isNotFound());
        read(VISITOR, "/listings/" + listing).andExpect(jsonPath("$.ownerVerified").value(false));
        read(semsar, "/semsars/me").andExpect(status().isForbidden());
    }

    @Test
    void onlySemsarsHaveAProfessionalProfile() throws Exception {
        for (Member member : List.of(member("Membre"), member("Propriétaire", "OWNER"), admin)) {
            read(member, "/semsars/me").andExpect(status().isForbidden());
            change(member, "/semsars/me", PROFILE).andExpect(status().isForbidden());
            read(VISITOR, "/semsars/" + userId(member)).andExpect(status().isNotFound());
        }
        read(VISITOR, "/semsars/me").andExpect(status().isUnauthorized());
        change(VISITOR, "/semsars/me", PROFILE).andExpect(status().isUnauthorized());
    }

    /** The badge says that DarBikhir checked documents: a role given in Keycloak is not enough. */
    @Test
    void aKeycloakRoleGivesNoBadge() throws Exception {
        Member unchecked = member("Semsar Keycloak", "SEMSAR");
        change(unchecked, "/semsars/me", PROFILE).andExpect(jsonPath("$.published").value(false));
        read(VISITOR, "/semsars/" + userId(unchecked)).andExpect(status().isNotFound());
        read(VISITOR, "/listings/" + publishedListing(unchecked))
                .andExpect(jsonPath("$.ownerVerified").value(false));
    }

    @Test
    void invalidProfilesAreRefusedAndSimultaneousOnesAreKept() throws Exception {
        Member member = member("Semsar", "SEMSAR");
        change(member, "/semsars/me", "{\"activityZone\": \"\", \"presentation\": \"Texte\"}")
                .andExpect(status().isBadRequest());
        change(member, "/semsars/me", "{\"activityZone\": \"Rabat\", \"presentation\": \"%s\"}"
                .formatted("a".repeat(1001))).andExpect(status().isBadRequest());
        assertThat(together(List.of(
                () -> change(member, "/semsars/me", PROFILE),
                () -> change(member, "/semsars/me", PROFILE)))).containsOnly(200);
    }

    private String userId(Member member) throws Exception {
        return JsonPath.read(read(member, "/users/me").andReturn().getResponse().getContentAsString(), "$.id");
    }
}
