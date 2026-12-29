package com.darbikhir.listing;

import com.darbikhir.support.TestImages;
import com.darbikhir.support.TestJwtSupport;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.repository.UserRepository;
import com.jayway.jsonpath.JsonPath;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.SessionFactory;
import org.hibernate.stat.Statistics;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = "spring.jpa.properties.hibernate.generate_statistics=true")
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(TestJwtSupport.class)
class ListingIntegrationTests {

    private static final String LISTINGS = "/api/v1/listings";

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private EntityManagerFactory entityManagerFactory;

    @Value("${app.storage.local-root}")
    private Path storageRoot;

    private final String owner = token("kc-listing-owner", "Salma Idrissi", "USER", "OWNER");
    private final String otherOwner = token("kc-listing-other", "Karim Alaoui", "USER", "SEMSAR");
    private final String member = token("kc-listing-member", "Yassine Berrada", "USER");

    @BeforeEach
    void emptyListings() {
        jdbc.update("DELETE FROM listings");
        jdbc.update("UPDATE users SET status = 'ACTIVE'");
    }

    // --- Life cycle ---

    @Test
    void ownerCreatesPublishesEditsAndArchivesAListing() throws Exception {
        String id = create(owner, new Draft());
        mockMvc.perform(as(owner, get(LISTINGS + "/" + id)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("DRAFT"))
                .andExpect(jsonPath("$.ownerName").value("Salma Idrissi"))
                .andExpect(jsonPath("$.features", contains("WIFI", "ELEVATOR")))
                .andExpect(jsonPath("$.publishedAt").doesNotExist());

        // No photo yet.
        mockMvc.perform(as(owner, post(LISTINGS + "/" + id + "/publish"))).andExpect(status().is(422));
        addPhoto(owner, id).andExpect(status().isCreated()).andExpect(jsonPath("$.images", hasSize(1)));
        mockMvc.perform(as(owner, post(LISTINGS + "/" + id + "/publish")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PUBLISHED"))
                .andExpect(jsonPath("$.publishedAt").exists());
        mockMvc.perform(get(LISTINGS)).andExpect(jsonPath("$.content", hasSize(1)));

        Draft changes = new Draft();
        changes.price = "3900";
        changes.features = "\"PARKING\", \"WIFI\"";
        mockMvc.perform(as(owner, put(LISTINGS + "/" + id)).contentType(MediaType.APPLICATION_JSON).content(changes.json()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PUBLISHED"))
                .andExpect(jsonPath("$.price").value(3900))
                .andExpect(jsonPath("$.features", contains("WIFI", "PARKING")));

        mockMvc.perform(as(owner, post(LISTINGS + "/" + id + "/archive")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ARCHIVED"));
        mockMvc.perform(get(LISTINGS)).andExpect(jsonPath("$.content", empty()));
        mockMvc.perform(get(LISTINGS + "/" + id)).andExpect(status().isNotFound());
        mockMvc.perform(as(owner, get(LISTINGS + "/mine")))
                .andExpect(jsonPath("$.content[0].status").value("ARCHIVED"));
    }

    @Test
    void onlyOwnersAndSemsarsCanCreateListings() throws Exception {
        MockHttpServletRequestBuilder request = post(LISTINGS)
                .contentType(MediaType.APPLICATION_JSON).content(new Draft().json());
        mockMvc.perform(request).andExpect(status().isUnauthorized());
        mockMvc.perform(as(member, post(LISTINGS)).contentType(MediaType.APPLICATION_JSON).content(new Draft().json()))
                .andExpect(status().isForbidden());
        mockMvc.perform(as(member, get(LISTINGS + "/mine"))).andExpect(status().isForbidden());

        // The role activated from the profile is enough, without a new token.
        String future = token("kc-listing-future-owner", "Nadia", "USER");
        mockMvc.perform(as(future, post("/api/v1/users/me/roles/owner"))).andExpect(status().isOk());
        create(future, new Draft());
        create(otherOwner, new Draft());
    }

    @Test
    void nobodyCanTouchSomeoneElsesListing() throws Exception {
        String id = publish(owner, new Draft());
        String imageId = firstImageId(owner, id);

        mockMvc.perform(as(otherOwner, put(LISTINGS + "/" + id))
                        .contentType(MediaType.APPLICATION_JSON).content(new Draft().json()))
                .andExpect(status().isNotFound());
        mockMvc.perform(as(otherOwner, post(LISTINGS + "/" + id + "/archive"))).andExpect(status().isNotFound());
        mockMvc.perform(as(otherOwner, post(LISTINGS + "/" + id + "/publish"))).andExpect(status().isNotFound());
        addPhoto(otherOwner, id).andExpect(status().isNotFound());
        mockMvc.perform(as(otherOwner, delete(LISTINGS + "/" + id + "/images/" + imageId)))
                .andExpect(status().isNotFound());
        mockMvc.perform(as(otherOwner, get(LISTINGS + "/mine"))).andExpect(jsonPath("$.content", empty()));

        mockMvc.perform(get(LISTINGS + "/" + id)).andExpect(jsonPath("$.images", hasSize(1)));
    }

    @Test
    void draftsAndTheirPhotosStayPrivate() throws Exception {
        String id = create(owner, new Draft());
        addPhoto(owner, id).andExpect(status().isCreated());
        String photo = LISTINGS + "/" + id + "/images/" + firstImageId(owner, id);

        mockMvc.perform(get(LISTINGS)).andExpect(jsonPath("$.content", empty()));
        for (String path : List.of(LISTINGS + "/" + id, photo)) {
            mockMvc.perform(get(path)).andExpect(status().isNotFound());
            mockMvc.perform(as(otherOwner, get(path))).andExpect(status().isNotFound());
        }
        mockMvc.perform(as(member, put(LISTINGS + "/" + id + "/favorite"))).andExpect(status().isNotFound());

        mockMvc.perform(as(owner, get(photo)))
                .andExpect(status().isOk())
                .andExpect(header().string("Cache-Control", "no-store"));
    }

    @Test
    void exactAddressIsOnlyShownToTheOwner() throws Exception {
        String id = publish(owner, new Draft());

        mockMvc.perform(as(owner, get(LISTINGS + "/" + id)))
                .andExpect(jsonPath("$.address").value("12 rue Al Massira"));
        for (String token : new String[]{null, member}) {
            mockMvc.perform(as(token, get(LISTINGS + "/" + id)))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.address").doesNotExist())
                    .andExpect(content().string(org.hamcrest.Matchers.not(containsString("Al Massira"))));
        }
    }

    @Test
    void listingsOfASuspendedOwnerDisappear() throws Exception {
        String id = publish(owner, new Draft());
        mockMvc.perform(as(member, put(LISTINGS + "/" + id + "/favorite"))).andExpect(status().isNoContent());
        User user = userRepository.findByKeycloakId("kc-listing-owner").orElseThrow();
        user.setStatus(UserStatus.SUSPENDED);
        userRepository.save(user);

        mockMvc.perform(get(LISTINGS)).andExpect(jsonPath("$.content", empty()));
        mockMvc.perform(get(LISTINGS + "/" + id)).andExpect(status().isNotFound());
        mockMvc.perform(as(member, get(LISTINGS + "/favorites"))).andExpect(jsonPath("$.content", empty()));
        mockMvc.perform(as(owner, post(LISTINGS)).contentType(MediaType.APPLICATION_JSON).content(new Draft().json()))
                .andExpect(status().isForbidden());
        mockMvc.perform(as(owner, get(LISTINGS + "/mine"))).andExpect(status().isForbidden());
    }

    // --- Validation ---

    @Test
    void invalidListingsAreRejectedWithDetails() throws Exception {
        Draft draft = new Draft();
        draft.title = "abc";
        draft.price = "0";
        mockMvc.perform(as(owner, post(LISTINGS)).contentType(MediaType.APPLICATION_JSON).content(draft.json()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.details", hasSize(2)));

        Draft unknownFeature = new Draft();
        unknownFeature.features = "\"SWIMMING_WITH_SHARKS\"";
        mockMvc.perform(as(owner, post(LISTINGS)).contentType(MediaType.APPLICATION_JSON).content(unknownFeature.json()))
                .andExpect(status().isBadRequest());
    }

    @Test
    void thePlaceOnTheMapIsRequired() throws Exception {
        String complete = new Draft().json();
        String withoutPlace = complete.replace("\"latitude\": 33.58361, \"longitude\": -7.63672, ", "");
        String id = create(owner, new Draft());
        for (String refused : List.of(
                withoutPlace,
                complete.replace("\"longitude\": -7.63672, ", ""),
                complete.replace("33.58361", "91"),
                complete.replace("-7.63672", "-181"))) {
            assertThat(refused).isNotEqualTo(complete);
            mockMvc.perform(as(owner, post(LISTINGS)).contentType(MediaType.APPLICATION_JSON).content(refused))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error").value("VALIDATION_ERROR"));
            mockMvc.perform(as(owner, put(LISTINGS + "/" + id)).contentType(MediaType.APPLICATION_JSON).content(refused))
                    .andExpect(status().isBadRequest());
        }
    }

    @Test
    void onlyTheOwnerReadsThePlaceInTheListing() throws Exception {
        String id = publish(owner, new Draft());

        mockMvc.perform(as(owner, get(LISTINGS + "/" + id)))
                .andExpect(jsonPath("$.latitude").value(33.584))
                .andExpect(jsonPath("$.longitude").value(-7.637));
        for (MockHttpServletRequestBuilder request : List.of(
                get(LISTINGS + "/" + id), as(otherOwner, get(LISTINGS + "/" + id)))) {
            mockMvc.perform(request)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.latitude").value(nullValue()))
                    .andExpect(jsonPath("$.longitude").value(nullValue()));
        }
    }

    @Test
    void invalidSearchParametersReturn400() throws Exception {
        for (String query : List.of(
                "minPrice=5000&maxPrice=100", "size=500", "size=0", "page=-1", "propertyType=CASTLE",
                "minPrice=abc", "availableOn=tomorrow", "features=NOPE", "sort=owner.email")) {
            mockMvc.perform(get(LISTINGS + "?" + query))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error").value("VALIDATION_ERROR"));
        }
        mockMvc.perform(as(owner, get(LISTINGS + "/mine?size=500"))).andExpect(status().isBadRequest());
        mockMvc.perform(get(LISTINGS + "/not-a-uuid")).andExpect(status().isBadRequest());
    }

    // --- Search ---

    @Test
    void searchCombinesTheFilters() throws Exception {
        Draft casa = new Draft();
        casa.title = "Appartement lumineux";
        casa.price = "4500";
        String casaId = publish(owner, casa);

        Draft fes = new Draft();
        fes.title = "Chambre calme 100% meublée";
        fes.city = "Fès";
        fes.district = "Médina";
        fes.price = "1500";
        fes.propertyType = "ROOM";
        fes.rentalType = "COLOCATION";
        fes.bedrooms = 1;
        fes.furnished = true;
        fes.availableFrom = "\"2027-06-01\"";
        fes.features = "\"QUIET\", \"NON_SMOKING\", \"WIFI\"";
        String fesId = publish(otherOwner, fes);

        assertFound("", casaId, fesId);
        assertFound("q=medina", fesId);
        assertFound("q=FES chambre", fesId);
        assertFound("q=chambre casablanca");
        assertFound("q=100%", fesId);
        assertFound("q=_");
        assertFound("city=fes", fesId);
        assertFound("city=CASABLANCA", casaId);
        assertFound("minPrice=1500&maxPrice=1500", fesId);
        assertFound("minPrice=2000", casaId);
        assertFound("propertyType=ROOM", fesId);
        assertFound("rentalType=LONG_TERM", casaId);
        assertFound("minBedrooms=2", casaId);
        assertFound("furnished=true", fesId);
        assertFound("availableOn=2027-05-31", casaId);
        assertFound("availableOn=2027-06-01", casaId, fesId);
        assertFound("features=WIFI", casaId, fesId);
        assertFound("features=WIFI,QUIET", fesId);
        assertFound("features=QUIET&features=ELEVATOR");
        assertFound("city=fes&maxPrice=1000");
    }

    @Test
    void resultsAreSortedAndPagedWithoutDuplicates() throws Exception {
        for (int price : new int[]{3000, 1000, 2000, 2000, 2000}) {
            Draft draft = new Draft();
            draft.price = String.valueOf(price);
            publish(owner, draft);
        }

        String all = body(get(LISTINGS + "?sort=PRICE_ASC"));
        List<Number> prices = JsonPath.read(all, "$.content[*].price");
        assertThat(prices).extracting(Number::intValue).containsExactly(1000, 2000, 2000, 2000, 3000);

        List<String> paged = Stream.of(0, 1, 2)
                .map(page -> JsonPath.<List<String>>read(
                        body(get(LISTINGS + "?sort=PRICE_ASC&size=2&page=" + page)), "$.content[*].id"))
                .flatMap(List::stream)
                .toList();
        assertThat(paged).isEqualTo(JsonPath.<List<String>>read(all, "$.content[*].id"));
        mockMvc.perform(get(LISTINGS + "?size=2"))
                .andExpect(jsonPath("$.totalElements").value(5))
                .andExpect(jsonPath("$.last").value(false));
    }

    @Test
    void searchDoesNotRunOneQueryPerListing() throws Exception {
        for (int i = 0; i < 6; i++) {
            publish(i % 2 == 0 ? owner : otherOwner, new Draft());
        }
        Statistics statistics = entityManagerFactory.unwrap(SessionFactory.class).getStatistics();
        statistics.clear();

        mockMvc.perform(get(LISTINGS)).andExpect(jsonPath("$.content", hasSize(6)));

        // Listings with their owner, photos, features; the count is skipped when one page holds everything.
        assertThat(statistics.getPrepareStatementCount()).isLessThanOrEqualTo(4);
    }

    // --- Photos ---

    @Test
    void publishedPhotosArePublicAndServedAsJpeg() throws Exception {
        String id = publish(owner, new Draft());
        String url = JsonPath.read(body(get(LISTINGS + "/" + id)), "$.images[0].url");

        byte[] photo = mockMvc.perform(get(url))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.IMAGE_JPEG))
                .andExpect(header().string("Cache-Control", containsString("public")))
                .andExpect(header().string("X-Content-Type-Options", "nosniff"))
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(TestImages.decode(photo).getWidth()).isEqualTo(120);
    }

    @Test
    void uploadsThatAreNotPhotosAreRejectedAndLeaveNoFile() throws Exception {
        String id = create(owner, new Draft());
        long before = storedFiles();

        MockMultipartFile fake = new MockMultipartFile(
                "file", "photo.jpg", "image/jpeg", "<html>not a photo</html>".getBytes());
        mockMvc.perform(as(owner, multipart(LISTINGS + "/" + id + "/images").file(fake)))
                .andExpect(status().isBadRequest());
        mockMvc.perform(as(owner, multipart(LISTINGS + "/" + id + "/images"))).andExpect(status().isBadRequest());

        assertThat(storedFiles()).isEqualTo(before);
    }

    @Test
    void photosAreLimitedAndDeletedFromDisk() throws Exception {
        String id = create(owner, new Draft());
        long before = storedFiles();
        for (int i = 0; i < 8; i++) {
            addPhoto(owner, id).andExpect(status().isCreated());
        }
        addPhoto(owner, id).andExpect(status().is(422));
        assertThat(storedFiles()).isEqualTo(before + 8);

        List<String> images = JsonPath.read(body(as(owner, get(LISTINGS + "/" + id))), "$.images[*].id");
        mockMvc.perform(as(owner, post(LISTINGS + "/" + id + "/publish"))).andExpect(status().isOk());
        for (String imageId : images.subList(0, 7)) {
            mockMvc.perform(as(owner, delete(LISTINGS + "/" + id + "/images/" + imageId))).andExpect(status().isOk());
        }
        assertThat(storedFiles()).isEqualTo(before + 1);

        // A published listing keeps its last photo.
        mockMvc.perform(as(owner, delete(LISTINGS + "/" + id + "/images/" + images.get(7))))
                .andExpect(status().is(422));
        assertThat(storedFiles()).isEqualTo(before + 1);
    }

    // --- Favorites ---

    @Test
    void membersManageTheirFavorites() throws Exception {
        String first = publish(owner, new Draft());
        String second = publish(owner, new Draft());
        mockMvc.perform(put(LISTINGS + "/" + first + "/favorite")).andExpect(status().isUnauthorized());
        mockMvc.perform(get(LISTINGS + "/favorites")).andExpect(status().isUnauthorized());

        for (String id : List.of(first, first, second)) {
            mockMvc.perform(as(member, put(LISTINGS + "/" + id + "/favorite"))).andExpect(status().isNoContent());
        }
        mockMvc.perform(as(member, get(LISTINGS + "/favorites")))
                .andExpect(jsonPath("$.content[*].id", contains(second, first)))
                .andExpect(jsonPath("$.content[0].favorite").value(true));
        mockMvc.perform(as(otherOwner, get(LISTINGS + "/favorites"))).andExpect(jsonPath("$.content", empty()));
        mockMvc.perform(as(member, get(LISTINGS))).andExpect(jsonPath("$.content[*].favorite", contains(true, true)));
        mockMvc.perform(get(LISTINGS)).andExpect(jsonPath("$.content[*].favorite", contains(false, false)));

        for (int i = 0; i < 2; i++) {
            mockMvc.perform(as(member, delete(LISTINGS + "/" + first + "/favorite"))).andExpect(status().isNoContent());
        }
        mockMvc.perform(as(member, get(LISTINGS + "/" + first))).andExpect(jsonPath("$.favorite").value(false));
        mockMvc.perform(as(owner, post(LISTINGS + "/" + second + "/archive"))).andExpect(status().isOk());
        mockMvc.perform(as(member, get(LISTINGS + "/favorites"))).andExpect(jsonPath("$.content", empty()));
        mockMvc.perform(as(member, put(LISTINGS + "/" + UUID.randomUUID() + "/favorite")))
                .andExpect(status().isNotFound());
    }

    // --- Helpers ---

    private static class Draft {
        String title = "Appartement à Maârif";
        String city = "Casablanca";
        String district = "Maârif";
        String price = "4500";
        String propertyType = "APARTMENT";
        String rentalType = "LONG_TERM";
        int bedrooms = 2;
        boolean furnished = false;
        String availableFrom = "null";
        String features = "\"ELEVATOR\", \"WIFI\"";

        String json() {
            return """
                    {"title": "%s", "description": "Proche du tramway et des commerces.", "city": "%s",
                     "district": "%s", "address": "12 rue Al Massira",
                     "latitude": 33.58361, "longitude": -7.63672, "price": %s, "propertyType": "%s",
                     "rentalType": "%s", "bedrooms": %d, "bathrooms": 1, "area": 80, "furnished": %b,
                     "availableFrom": %s, "features": [%s]}
                    """.formatted(title, city, district, price, propertyType, rentalType, bedrooms, furnished,
                    availableFrom, features);
        }
    }

    private void assertFound(String query, String... expectedIds) throws Exception {
        MockHttpServletRequestBuilder request = get(LISTINGS);
        for (String pair : query.isEmpty() ? new String[0] : query.split("&")) {
            String[] parts = pair.split("=", 2);
            request.param(parts[0], parts[1]);
        }
        mockMvc.perform(request)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[*].id", containsInAnyOrder(expectedIds)));
    }

    private String create(String token, Draft draft) throws Exception {
        String response = mockMvc.perform(as(token, post(LISTINGS))
                        .contentType(MediaType.APPLICATION_JSON).content(draft.json()))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        return JsonPath.read(response, "$.id");
    }

    private String publish(String token, Draft draft) throws Exception {
        String id = create(token, draft);
        addPhoto(token, id).andExpect(status().isCreated());
        mockMvc.perform(as(token, post(LISTINGS + "/" + id + "/publish"))).andExpect(status().isOk());
        return id;
    }

    private ResultActions addPhoto(String token, String listingId) throws Exception {
        MockMultipartFile photo = new MockMultipartFile("file", "photo.png", "image/png", TestImages.png(120, 80));
        return mockMvc.perform(as(token, multipart(LISTINGS + "/" + listingId + "/images").file(photo)));
    }

    private String firstImageId(String token, String listingId) {
        return JsonPath.read(body(as(token, get(LISTINGS + "/" + listingId))), "$.images[0].id");
    }

    private String body(org.springframework.test.web.servlet.RequestBuilder request) {
        try {
            return mockMvc.perform(request).andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    private long storedFiles() throws IOException {
        if (!Files.exists(storageRoot)) {
            return 0;
        }
        try (Stream<Path> files = Files.walk(storageRoot)) {
            return files.filter(Files::isRegularFile).count();
        }
    }

    private static <T extends org.springframework.test.web.servlet.request.AbstractMockHttpServletRequestBuilder<T>> T as(
            String token, T request) {
        return token == null ? request : request.header("Authorization", token);
    }

    private static String token(String subject, String name, String... roles) {
        return "Bearer " + TestJwtSupport.createToken(subject, subject + "@darbikhir.ma", name, List.of(roles));
    }
}
