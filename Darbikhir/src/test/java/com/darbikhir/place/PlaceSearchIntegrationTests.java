package com.darbikhir.place;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.place.dto.PlaceKind;
import com.darbikhir.place.dto.PlaceResponse;
import com.darbikhir.place.service.PlaceProvider;
import com.darbikhir.place.service.PlaceProviderException;
import com.darbikhir.support.ApiIntegrationTest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.ResultActions;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@TestPropertySource(properties = "app.limits.place-searches-per-hour=5")
class PlaceSearchIntegrationTests extends ApiIntegrationTest {

    private static final PlaceResponse MALL =
            new PlaceResponse("Morocco Mall", PlaceKind.SHOP, "Casablanca", 33.576, -7.707, null);

    @MockitoBean
    private PlaceProvider provider;

    private Member member;

    @BeforeEach
    void setUp() {
        member = member("Nadia");
        when(provider.search(anyString(), any())).thenReturn(List.of());
    }

    @Test
    void aMemberFindsAPlaceOfTheMap() throws Exception {
        String text = unique("morocco mall");
        when(provider.search(eq(text), any())).thenReturn(List.of(MALL));
        search(member, text)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.places", hasSize(1)))
                .andExpect(jsonPath("$.places[0].name").value("Morocco Mall"))
                .andExpect(jsonPath("$.places[0].kind").value("SHOP"))
                .andExpect(jsonPath("$.places[0].address").value("Casablanca"))
                .andExpect(jsonPath("$.places[0].lat").value(33.576))
                .andExpect(jsonPath("$.ignoredWords", empty()))
                .andExpect(jsonPath("$.isComplete").value(true));
    }

    @Test
    void theProviderOnlyLearnsAnApproximatePosition() throws Exception {
        String text = unique("pharmacie");
        search(member, text, "33.583612", "-7.636749").andExpect(status().isOk());
        verify(provider).search(text, new GeoPoint(33.58, -7.64));
    }

    @Test
    void aKnownDistrictComesFirstDespiteAMistake() throws Exception {
        when(provider.search(eq("hay hasani"), any())).thenReturn(List.of(
                new PlaceResponse("Hay Hassani", PlaceKind.DISTRICT, "Casablanca", 33.566, -7.674, null), MALL));
        search(member, "hay hasani")
                .andExpect(jsonPath("$.places", hasSize(2)))
                .andExpect(jsonPath("$.places[0].name").value("Hay Hassani"))
                .andExpect(jsonPath("$.places[0].zoneKey").value("casablanca/hay hassani"))
                .andExpect(jsonPath("$.places[1].name").value("Morocco Mall"));
    }

    @Test
    void theWordFoundNowhereIsSaid() throws Exception {
        String known = unique("emsi");
        when(provider.search(eq(known), any())).thenReturn(List.of(MALL));
        search(member, known + " ornagers")
                .andExpect(jsonPath("$.places", hasSize(1)))
                .andExpect(jsonPath("$.ignoredWords", contains("ornagers")));
        search(member, "xyzt " + known)
                .andExpect(jsonPath("$.places", hasSize(1)))
                .andExpect(jsonPath("$.ignoredWords", contains("xyzt")));
    }

    @Test
    void aStreetWithoutItsNumberIsNotTheExactAddress() throws Exception {
        PlaceResponse street =
                new PlaceResponse("Rue Ibn Batouta", PlaceKind.STREET, "Casablanca", 33.59, -7.62, null);
        PlaceResponse house =
                new PlaceResponse("14 Rue Ibn Batouta", PlaceKind.ADDRESS, "Casablanca", 33.59, -7.62, null);
        PlaceResponse otherStreet =
                new PlaceResponse("Agence", PlaceKind.OTHER, "12 Rue Ibn Sina, Casablanca", 33.58, -7.65, null);
        when(provider.search(eq("12 rue ibn batouta"), any())).thenReturn(List.of(street, otherStreet));
        when(provider.search(eq("14 rue ibn batouta"), any())).thenReturn(List.of(house, street));
        search(member, "12 rue ibn batouta").andExpect(jsonPath("$.ignoredWords", contains("12")));
        search(member, "14 rue ibn batouta").andExpect(jsonPath("$.ignoredWords", empty()));
    }

    @Test
    void aShortNameHidesTheNamesThatOnlyLookLikeIt() throws Exception {
        when(provider.search(eq("narsa"), any())).thenReturn(List.of(
                new PlaceResponse("Nara", PlaceKind.FOOD, "Casablanca", 33.59, -7.63, null),
                new PlaceResponse("NARSA Biougra", PlaceKind.OTHER, "Biougra", 30.22, -9.38, null)));
        search(member, "narsa").andExpect(jsonPath("$.places[*].name", contains("NARSA Biougra")));
        when(provider.search(eq("nrasa"), any())).thenReturn(List.of(MALL));
        search(member, "nrasa").andExpect(jsonPath("$.places", hasSize(1)));
    }

    @Test
    void aKnownPlaceIsNotRepeated() throws Exception {
        when(provider.search(eq("twin center"), any())).thenReturn(List.of(
                new PlaceResponse("Twin Center", PlaceKind.SHOP, "Casablanca", 33.5867, -7.6325, null),
                new PlaceResponse("Twin Center", PlaceKind.STATION, "Casablanca", 33.5867, -7.6325, null)));
        search(member, "twin center").andExpect(jsonPath("$.places[*].kind", contains("LANDMARK", "STATION")));
    }

    @Test
    void thePiecesOfAStreetAreShownOnce() throws Exception {
        String text = unique("boulevard");
        when(provider.search(eq(text), any())).thenReturn(List.of(
                new PlaceResponse("Boulevard Zerktouni", PlaceKind.STREET, "Casablanca", 33.590, -7.630, null),
                new PlaceResponse("Boulevard Zerktouni", PlaceKind.STREET, "Casablanca", 33.620, -7.590, null),
                new PlaceResponse("Boulevard Zerktouni", PlaceKind.STREET, "Marrakech", 31.635, -8.010, null)));
        search(member, text).andExpect(jsonPath("$.places", hasSize(2)));
    }

    @Test
    void theSameSearchIsAskedOnce() throws Exception {
        String text = unique("gare");
        when(provider.search(eq(text), any())).thenReturn(List.of(MALL));
        search(member, text).andExpect(status().isOk());
        search(member("Karim"), text.toUpperCase()).andExpect(jsonPath("$.places", hasSize(1)));
        verify(provider, times(1)).search(anyString(), any());
    }

    @Test
    void knownDistrictsStayAvailableWithoutTheProvider(CapturedOutput output) throws Exception {
        when(provider.search(anyString(), any())).thenThrow(new PlaceProviderException("down"));
        search(member, "Maarif")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.places[*].zoneKey", hasItem("casablanca/maarif")))
                .andExpect(jsonPath("$.isComplete").value(false));
        String secret = unique("clinique");
        search(member, secret).andExpect(jsonPath("$.places", empty()));
        assertThat(output.getAll()).contains("Place search without the map service").doesNotContain(secret);
    }

    @Test
    void visitorsAndSuspendedMembersCannotSearch() throws Exception {
        search(VISITOR, "gare").andExpect(status().isUnauthorized());
        search(member, "agdal").andExpect(status().isOk());
        jdbc.update("UPDATE users SET status = 'SUSPENDED' WHERE keycloak_id = ?", member.subject());
        search(member, "gare suspendue").andExpect(status().isForbidden());
        verify(provider, never()).search(eq("gare suspendue"), any());
    }

    @Test
    void searchesAreLimitedPerMember() throws Exception {
        for (int i = 0; i < 5; i++) {
            search(member, "agdal").andExpect(status().isOk());
        }
        search(member, "agdal").andExpect(status().isTooManyRequests());
        search(member("Karim"), "agdal").andExpect(status().isOk());
    }

    @Test
    void anInvalidSearchIsRefused() throws Exception {
        search(member, "a").andExpect(status().isBadRequest());
        search(member, "a".repeat(101)).andExpect(status().isBadRequest());
        search(member, "gare", "95", "0").andExpect(status().isBadRequest());
        search(member, "gare", "33", null).andExpect(status().isBadRequest());
        read(member, "/places/search").andExpect(status().isBadRequest());
    }

    private ResultActions search(Member who, String text) throws Exception {
        return search(who, text, null, null);
    }

    private ResultActions search(Member who, String text, String lat, String lng) throws Exception {
        var request = get(API + "/places/search").param("q", text);
        if (who.token() != null) {
            request.header("Authorization", who.token());
        }
        if (lat != null) {
            request.param("lat", lat);
        }
        if (lng != null) {
            request.param("lng", lng);
        }
        return mockMvc.perform(request);
    }

    /** Answers are kept between the tests: a new word each time. */
    private static String unique(String text) {
        return text + UUID.randomUUID().toString().replaceAll("[^a-f]", "");
    }
}
