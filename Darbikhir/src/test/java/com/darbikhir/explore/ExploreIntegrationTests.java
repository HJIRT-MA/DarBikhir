package com.darbikhir.explore;

import com.darbikhir.listing.service.ListingPositions;
import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.user.entity.UserStatus;
import com.jayway.jsonpath.JsonPath;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.SessionFactory;
import org.hibernate.stat.Statistics;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.ResultActions;

import java.sql.Timestamp;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.closeTo;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@TestPropertySource(properties = "spring.jpa.properties.hibernate.generate_statistics=true")
class ExploreIntegrationTests extends ApiIntegrationTest {

    private static final double LAT = 33.5836;
    private static final double LNG = -7.6367;
    private static final String AROUND_MAARIF = "/listings/explore?lat=33.5836&lng=-7.6367&radiusKm=2";
    /** One kilometer to the north, in degrees. */
    private static final double KM = 0.008993;

    @Autowired
    private ListingPositions positions;

    @Autowired
    private EntityManagerFactory entityManagerFactory;

    private final Member owner = member("Salma Idrissi", "OWNER");
    private final Member seeker = member("Yassine Berrada");
    private final Member admin = member("Admin", "ADMIN");

    @BeforeEach
    void emptyListings() {
        jdbc.update("DELETE FROM listings");
    }

    // --- Area ---

    @Test
    void separatesTheZoneFromTheOffersAroundIt() throws Exception {
        String far = listingAt(owner, 1.5, 4500);
        String close = listingAt(owner, 0.5, 4500);
        String nextZone = listingAt(owner, 4, 4500);
        listingAt(owner, 9, 4500);

        read(VISITOR, AROUND_MAARIF)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.primaryOffers[*].id", contains(close, far)))
                .andExpect(jsonPath("$.primaryOffers[0].isPrimaryMatch").value(true))
                .andExpect(jsonPath("$.primaryOffers[0].distanceMeters", closeTo(500.0, 10.0), Double.class))
                .andExpect(jsonPath("$.nearbyOffers[*].id", contains(nextZone)))
                .andExpect(jsonPath("$.nearbyOffers[0].isPrimaryMatch").value(false))
                .andExpect(jsonPath("$.totalInZone").value(2))
                .andExpect(jsonPath("$.suggestedZoneName").value("Maârif"));

        read(VISITOR, AROUND_MAARIF + "&includeNearbyAlternatives=false")
                .andExpect(jsonPath("$.primaryOffers", hasSize(2)))
                .andExpect(jsonPath("$.nearbyOffers", empty()));
    }

    @Test
    void anEmptyZoneStillShowsTheClosestOffers() throws Exception {
        String nextZone = listingAt(owner, 3, 4500);

        read(VISITOR, AROUND_MAARIF)
                .andExpect(jsonPath("$.primaryOffers", empty()))
                .andExpect(jsonPath("$.totalInZone").value(0))
                .andExpect(jsonPath("$.nearbyOffers[*].id", contains(nextZone)));
    }

    @Test
    void searchesTheVisiblePartOfTheMap() throws Exception {
        String inside = listingAt(owner, 0, 4500);
        String justOutside = listingAt(owner, 1.4, 4500);
        listingAt(owner, 5, 4500);
        String box = "/listings/explore?minLat=" + (LAT - KM) + "&maxLat=" + (LAT + KM)
                + "&minLng=" + (LNG - 0.01) + "&maxLng=" + (LNG + 0.01);

        read(VISITOR, box)
                .andExpect(jsonPath("$.primaryOffers[*].id", contains(inside)))
                .andExpect(jsonPath("$.nearbyOffers[*].id", contains(justOutside)));
        // Distances are measured from the anchor, not from the middle of the screen.
        read(VISITOR, box + "&anchorLat=" + (LAT + 2 * KM) + "&anchorLng=" + LNG)
                .andExpect(jsonPath("$.primaryOffers[0].distanceMeters", closeTo(2000.0, 20.0), Double.class));
    }

    @Test
    void theFiltersOfTheSearchApplyToBothGroups() throws Exception {
        String match = listingAt(owner, 0.5, 3500);
        String nearbyMatch = listingAt(owner, 4, 3900);
        listingAt(owner, 0.6, 4500);
        listingAt(owner, 4.1, 4500);
        String studio = listingAt(owner, 0.7, 3500);
        jdbc.update("UPDATE listings SET property_type = 'STUDIO' WHERE id = ?", UUID.fromString(studio));

        read(VISITOR, AROUND_MAARIF + "&maxPrice=4000&propertyType=APARTMENT&rentalType=LONG_TERM")
                .andExpect(jsonPath("$.primaryOffers[*].id", contains(match)))
                .andExpect(jsonPath("$.nearbyOffers[*].id", contains(nearbyMatch)));
        read(VISITOR, AROUND_MAARIF + "&minPrice=4000").andExpect(jsonPath("$.totalInZone").value(1));
        read(VISITOR, AROUND_MAARIF + "&q=introuvable")
                .andExpect(jsonPath("$.primaryOffers", empty()))
                .andExpect(jsonPath("$.nearbyOffers", empty()));
        // Not an injection: only a text that no listing contains.
        read(VISITOR, AROUND_MAARIF + "&q=' OR 1=1 --").andExpect(jsonPath("$.totalInZone").value(0));
    }

    @Test
    void pagesHaveNoDuplicatesAndOnlyTheFirstHasAlternatives() throws Exception {
        for (int i = 0; i < 5; i++) {
            // Same distance: only the id can order them.
            listingAt(owner, 0.5, 4500);
        }
        listingAt(owner, 4, 4500);
        List<String> seen = new ArrayList<>();
        for (int page = 0; page < 3; page++) {
            String body = read(VISITOR, AROUND_MAARIF + "&size=2&page=" + page)
                    .andExpect(jsonPath("$.totalInZone").value(5))
                    .andExpect(jsonPath("$.nearbyOffers", hasSize(page == 0 ? 1 : 0)))
                    .andReturn().getResponse().getContentAsString();
            seen.addAll(JsonPath.read(body, "$.primaryOffers[*].id"));
        }
        assertThat(seen).hasSize(5).doesNotHaveDuplicates();
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "",
            "?lat=33.5",
            "?lat=33.5&lng=-7.6&minLat=33",
            "?lat=33.5&lng=-7.6&minLat=33&maxLat=34&minLng=-8&maxLng=-7",
            "?minLat=33&maxLat=34&minLng=-8",
            "?minLat=34&maxLat=33&minLng=-8&maxLng=-7",
            "?minLat=33&maxLat=34&minLng=-7&maxLng=-8",
            "?minLat=33&maxLat=34&minLng=-8&maxLng=-7&radiusKm=2",
            "?lat=91&lng=-7.6",
            "?lat=33.5&lng=-181",
            "?lat=NaN&lng=-7.6",
            "?lat=33.5&lng=Infinity",
            "?minLat=NaN&maxLat=34&minLng=-8&maxLng=-7",
            "?lat=abc&lng=-7.6",
            "?lat=33.5&lng=-7.6&radiusKm=0",
            "?lat=33.5&lng=-7.6&radiusKm=51",
            "?lat=33.5&lng=-7.6&radiusKm=NaN",
            "?lat=33.5&lng=-7.6&anchorLat=33.5",
            "?lat=33.5&lng=-7.6&anchorLat=100&anchorLng=0",
            "?lat=33.5&lng=-7.6&minPrice=-1",
            "?lat=33.5&lng=-7.6&minPrice=500&maxPrice=100",
            "?lat=33.5&lng=-7.6&size=51",
            "?lat=33.5&lng=-7.6&size=0",
            "?lat=33.5&lng=-7.6&page=-1",
            "?lat=33.5&lng=-7.6&propertyType=CASTLE",
    })
    void invalidAreasAnswer400(String query) throws Exception {
        read(VISITOR, "/listings/explore" + query).andExpect(status().isBadRequest());
    }

    @Test
    void theEdgesOfTheWorldAreAccepted() throws Exception {
        listingAt(owner, 0, 4500);
        for (String query : List.of("?lat=90&lng=180", "?lat=-90&lng=-180&radiusKm=50",
                "?minLat=-90&maxLat=90&minLng=-180&maxLng=180",
                // The antipode, where asin would fail in PostgreSQL.
                "?minLat=-90&maxLat=90&minLng=-180&maxLng=180&anchorLat=-33.5836&anchorLng=172.3633")) {
            read(VISITOR, "/listings/explore" + query).andExpect(status().isOk());
        }
    }

    // --- Privacy and moderation ---

    @Test
    void hiddenDraftArchivedAndSuspendedListingsNeverAppear() throws Exception {
        String visible = listingAt(owner, 0.1, 4500);
        String draft = draftListing(owner);
        String archived = listingAt(owner, 0.2, 4500);
        create(owner, "/listings/" + archived + "/archive", null).andExpect(status().isOk());
        String hidden = listingAt(owner, 0.3, 4500);
        hideAsAdministrator(hidden);
        Member suspended = member("Suspendu", "OWNER");
        String ofSuspended = listingAt(suspended, 0.4, 4500);
        setStatus(suspended, UserStatus.SUSPENDED);

        // Not even for their owner or an administrator: the map only shows what everyone can see.
        for (Member viewer : List.of(VISITOR, seeker, owner, admin)) {
            ResultActions answer = read(viewer, AROUND_MAARIF)
                    .andExpect(jsonPath("$.primaryOffers[*].id", contains(visible)))
                    .andExpect(jsonPath("$.nearbyOffers", empty()))
                    .andExpect(jsonPath("$.totalInZone").value(1));
            for (String secret : List.of(draft, archived, hidden, ofSuspended)) {
                answer.andExpect(content().string(not(containsString(secret))));
            }
        }
        read(VISITOR, "/listings/explore/zones")
                .andExpect(jsonPath("$[?(@.key == 'casablanca/maarif')].listings", contains(1)));
    }

    @Test
    void aPinOnlyHasPublicFields() throws Exception {
        String id = listingAt(owner, 0.5, 4500);
        jdbc.update("UPDATE listings SET address = '12 rue secrète' WHERE id = ?", UUID.fromString(id));
        jdbc.update("UPDATE users SET phone = '+212600000001' WHERE keycloak_id = ?", owner.subject());

        String body = read(VISITOR, AROUND_MAARIF)
                .andExpect(content().string(not(containsString("rue secr"))))
                .andExpect(content().string(not(containsString("+2126"))))
                .andExpect(content().string(not(containsString(owner.subject()))))
                .andExpect(content().string(not(containsString("Salma"))))
                .andExpect(content().string(not(containsString(userId(owner)))))
                .andReturn().getResponse().getContentAsString();
        Map<String, Object> pin = JsonPath.read(body, "$.primaryOffers[0]");
        // A new field must be a decision, not an accident.
        assertThat(pin.keySet()).isSubsetOf(Set.of(
                "id", "title", "lat", "lng", "isDistrictKnown", "city", "district", "price", "currency",
                "rentalPeriod", "propertyType", "rentalType", "bedrooms", "area", "furnished", "thumbnailUrl",
                "distanceMeters", "isVerifiedSemsar", "semsarPublicId", "isPrimaryMatch", "isMine", "isFavorited"));
        assertThat(pin).containsEntry("currency", "MAD").containsEntry("rentalPeriod", "MONTH")
                .containsEntry("isVerifiedSemsar", false);
        assertThat(pin.get("semsarPublicId")).isNull();
        assertThat(pin.get("isFavorited")).isNull();
        read(VISITOR, ((String) pin.get("thumbnailUrl")).substring(API.length())).andExpect(status().isOk());
    }

    @Test
    void aVerifiedSemsarHasABadgeAndAPublicPageButNoDocument() throws Exception {
        Member semsar = member("Karim Alaoui", "OWNER");
        String application = verifiedSemsar(semsar, admin);
        listingAt(semsar, 0.5, 4500);

        String body = read(VISITOR, AROUND_MAARIF)
                .andExpect(jsonPath("$.primaryOffers[0].isVerifiedSemsar").value(true))
                .andExpect(jsonPath("$.primaryOffers[0].semsarPublicId").value(userId(semsar)))
                .andExpect(content().string(not(containsString(application))))
                .andExpect(content().string(not(containsString("document"))))
                .andReturn().getResponse().getContentAsString();
        read(VISITOR, "/semsars/" + JsonPath.read(body, "$.primaryOffers[0].semsarPublicId"))
                .andExpect(status().isOk());

        // The SEMSAR role alone is not a verification.
        Member unverified = member("Sans badge", "SEMSAR");
        listingAt(unverified, 1, 4500);
        read(VISITOR, AROUND_MAARIF)
                .andExpect(jsonPath("$.primaryOffers[1].isVerifiedSemsar").value(false));
    }

    @Test
    void favoritesAndOwnListingsDependOnTheViewer() throws Exception {
        String id = listingAt(owner, 0.5, 4500);
        change(seeker, "/listings/" + id + "/favorite", null).andExpect(status().isNoContent());

        read(seeker, AROUND_MAARIF)
                .andExpect(jsonPath("$.primaryOffers[0].isFavorited").value(true))
                .andExpect(jsonPath("$.primaryOffers[0].isMine").value(false));
        read(owner, AROUND_MAARIF)
                .andExpect(jsonPath("$.primaryOffers[0].isFavorited").value(false))
                .andExpect(jsonPath("$.primaryOffers[0].isMine").value(true));
    }

    // --- Positions ---

    @Test
    void theOwnerChoosesThePlaceButOnlyItsSurroundingsAreKept() throws Exception {
        String id = publishedListing(owner);
        assertThat(position(id)).containsEntry("zone_key", "casablanca/maarif")
                .containsEntry("latitude", 33.584).containsEntry("longitude", -7.637);

        change(owner, "/listings/" + id, listingJson().replace("33.58361", "33.59049").replace("-7.63672", "-7.62951"))
                .andExpect(status().isOk());
        assertThat(position(id)).containsEntry("latitude", 33.59).containsEntry("longitude", -7.63);
        read(VISITOR, AROUND_MAARIF)
                .andExpect(jsonPath("$.primaryOffers[0].lat").value(33.59))
                .andExpect(jsonPath("$.primaryOffers[0].lng").value(-7.63))
                .andExpect(content().string(not(containsString("33.59049"))));
    }

    @Test
    void theZoneFollowsTheTextAndThePlaceStaysWhereTheOwnerPutIt() throws Exception {
        String id = publishedListing(owner);
        Map<String, String> zones = Map.of(
                listingJson().replace("\"district\": \"Maârif\"", "\"district\": \"Anfa\""), "casablanca/anfa",
                listingJson().replace("\"district\": \"Maârif\"", "\"district\": \"Ailleurs\""), "casablanca",
                listingJson().replace("\"Casablanca\"", "\"Aït Inconnu\""), "ait inconnu");
        for (Map.Entry<String, String> zone : zones.entrySet()) {
            change(owner, "/listings/" + id, zone.getKey()).andExpect(status().isOk());
            assertThat(position(id)).containsEntry("zone_key", zone.getValue()).containsEntry("latitude", 33.584);
            // Even in a city that the directory does not know, the listing is on the map.
            read(VISITOR, AROUND_MAARIF).andExpect(jsonPath("$.primaryOffers[0].isDistrictKnown").value(true));
        }
        read(VISITOR, "/listings/explore/zones").andExpect(status().isOk());

        positions.placeMissing();
        assertThat(position(id)).containsEntry("latitude", 33.584);
    }

    @Test
    void anOlderListingOnlyPlacedInItsCitySaysSo() throws Exception {
        UUID id = UUID.fromString(publishedListing(owner));
        jdbc.update("UPDATE listings SET district = 'Ailleurs', latitude = NULL, longitude = NULL, zone_key = NULL, "
                + "place_chosen = FALSE WHERE id = ?", id);
        positions.placeMissing();

        read(VISITOR, "/listings/explore?lat=33.5731&lng=-7.5898&radiusKm=2")
                .andExpect(jsonPath("$.primaryOffers[0].isDistrictKnown").value(false));
        // The form of the owner must ask for the place: a guess is not a choice.
        read(owner, "/listings/" + id).andExpect(jsonPath("$.latitude").value(nullValue()));
    }

    @Test
    void olderListingsArePlacedWithoutChangingTheirDate() throws Exception {
        UUID id = UUID.fromString(publishedListing(owner));
        jdbc.update("UPDATE listings SET latitude = NULL, longitude = NULL, zone_key = NULL, "
                + "place_chosen = FALSE WHERE id = ?", id);
        Timestamp edited = jdbc.queryForObject("SELECT updated_at FROM listings WHERE id = ?", Timestamp.class, id);
        read(VISITOR, AROUND_MAARIF).andExpect(jsonPath("$.totalInZone").value(0));

        positions.placeMissing();

        read(VISITOR, AROUND_MAARIF).andExpect(jsonPath("$.totalInZone").value(1));
        assertThat(jdbc.queryForObject("SELECT updated_at FROM listings WHERE id = ?", Timestamp.class, id))
                .isEqualTo(edited);
        Map<String, Object> placed = position(id.toString());
        positions.placeMissing();
        assertThat(position(id.toString())).isEqualTo(placed);
    }

    // --- Zones ---

    @Test
    void zonesCountTheVisibleListingsAndTheLowestMonthlyPrice() throws Exception {
        listingAt(owner, 0.1, 4500);
        listingAt(owner, 0.2, 3800);
        String perNight = listingAt(owner, 0.3, 300);
        jdbc.update("UPDATE listings SET rental_type = 'SHORT_TERM' WHERE id = ?", UUID.fromString(perNight));

        read(VISITOR, "/listings/explore/zones")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.key == 'casablanca/maarif')].listings", contains(3)))
                .andExpect(jsonPath("$[?(@.key == 'casablanca/maarif')].minMonthlyPrice", contains(3800.0)))
                .andExpect(jsonPath("$[?(@.key == 'casablanca')].listings", contains(3)))
                .andExpect(jsonPath("$[?(@.key == 'casablanca/anfa')].listings", contains(0)))
                .andExpect(jsonPath("$[?(@.name == 'Twin Center')].kind", contains("LANDMARK")))
                .andExpect(jsonPath("$[?(@.key == 'casablanca/lissasfa')].names[*]", hasItem("lissassfa")));
    }

    @Test
    void theMapDoesNotRunOneQueryPerListing() throws Exception {
        for (int i = 0; i < 6; i++) {
            listingAt(owner, 0.1 * i, 4500);
            listingAt(owner, 4 + 0.1 * i, 4500);
        }
        read(seeker, AROUND_MAARIF).andExpect(status().isOk());
        Statistics statistics = entityManagerFactory.unwrap(SessionFactory.class).getStatistics();
        statistics.clear();

        read(seeker, AROUND_MAARIF)
                .andExpect(jsonPath("$.primaryOffers", hasSize(6)))
                .andExpect(jsonPath("$.nearbyOffers", hasSize(6)));

        assertThat(statistics.getPrepareStatementCount()).isLessThanOrEqualTo(8);
    }

    // --- Helpers ---

    private String listingAt(Member author, double kilometersNorth, int price) throws Exception {
        String id = publishedListing(author);
        jdbc.update("UPDATE listings SET latitude = ?, longitude = ?, price = ? WHERE id = ?",
                LAT + kilometersNorth * KM, LNG, price, UUID.fromString(id));
        return id;
    }

    private void hideAsAdministrator(String listingId) throws Exception {
        create(seeker, "/reports", "{\"targetType\": \"LISTING\", \"targetId\": \"" + listingId + "\", \"reason\": \"FRAUD\"}")
                .andExpect(status().isCreated());
        String queue = read(admin, "/admin/reports").andReturn().getResponse().getContentAsString();
        List<String> reports = JsonPath.read(queue, "$.content[?(@.targetId == '" + listingId + "')].id");
        create(admin, "/admin/reports/" + reports.getFirst() + "/decision",
                "{\"action\": \"HIDE\", \"note\": \"Annonce frauduleuse\"}").andExpect(status().isOk());
    }

    private Map<String, Object> position(String id) {
        return jdbc.queryForMap(
                "SELECT zone_key, latitude, longitude FROM listings WHERE id = ?", UUID.fromString(id));
    }

    private String userId(Member member) {
        return jdbc.queryForObject("SELECT id FROM users WHERE keycloak_id = ?", UUID.class, member.subject()).toString();
    }
}
