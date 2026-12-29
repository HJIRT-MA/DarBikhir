package com.darbikhir.support;

import com.darbikhir.user.entity.UserStatus;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.AbstractMockHttpServletRequestBuilder;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Calls the API as different members. Members are new in every test, so hourly limits never mix. */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(TestJwtSupport.class)
@ExtendWith(OutputCaptureExtension.class)
public abstract class ApiIntegrationTest {

    protected static final String API = "/api/v1";

    @Autowired
    protected MockMvc mockMvc;

    @Autowired
    protected JdbcTemplate jdbc;

    /** @param token null for a visitor */
    protected record Member(String subject, String token) {
    }

    protected static final Member VISITOR = new Member(null, null);

    protected static Member member(String name, String... extraRoles) {
        String subject = "kc-" + UUID.randomUUID();
        List<String> roles = new ArrayList<>(List.of("USER"));
        roles.addAll(List.of(extraRoles));
        return new Member(subject, "Bearer "
                + TestJwtSupport.createToken(subject, subject + "@darbikhir.ma", name, roles));
    }

    protected ResultActions read(Member member, String path) throws Exception {
        return send(member, get(API + path), null);
    }

    protected ResultActions create(Member member, String path, String json) throws Exception {
        return send(member, post(API + path), json);
    }

    protected ResultActions change(Member member, String path, String json) throws Exception {
        return send(member, put(API + path), json);
    }

    protected ResultActions remove(Member member, String path) throws Exception {
        return send(member, delete(API + path), null);
    }

    protected ResultActions upload(Member member, String path, byte[] content) throws Exception {
        MockMultipartFile file = new MockMultipartFile("file", "upload", "application/octet-stream", content);
        return send(member, multipart(API + path).file(file), null);
    }

    private ResultActions send(Member member, AbstractMockHttpServletRequestBuilder<?> request, String json) throws Exception {
        if (member.token() != null) {
            request.header("Authorization", member.token());
        }
        if (json != null) {
            request.contentType(MediaType.APPLICATION_JSON).content(json);
        }
        return mockMvc.perform(request);
    }

    protected static String idOf(ResultActions created) throws Exception {
        String body = created.andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return JsonPath.read(body, "$.id");
    }

    protected String draftListing(Member owner) throws Exception {
        return idOf(create(owner, "/listings", listingJson()));
    }

    protected String publishedListing(Member owner) throws Exception {
        String id = draftListing(owner);
        upload(owner, "/listings/" + id + "/images", TestImages.png(120, 80)).andExpect(status().isCreated());
        create(owner, "/listings/" + id + "/publish", null).andExpect(status().isOk());
        return id;
    }

    /** Sends a complete semsar application and returns its id. */
    protected String submittedApplication(Member applicant) throws Exception {
        String id = idOf(create(applicant, "/semsar-applications", null));
        for (String kind : List.of("ID_FRONT", "ID_BACK", "PROFESSIONAL_PROOF")) {
            upload(applicant, "/semsar-applications/" + id + "/documents?kind=" + kind,
                    TestDocuments.pdf("/Kind /" + kind)).andExpect(status().isCreated());
        }
        create(applicant, "/semsar-applications/" + id + "/submit", "{\"proofType\": \"TRADE_REGISTER\"}")
                .andExpect(status().isOk());
        return id;
    }

    /** @return the id of the approved application */
    protected String verifiedSemsar(Member applicant, Member admin) throws Exception {
        String id = submittedApplication(applicant);
        create(admin, "/admin/semsar-applications/" + id + "/decision", "{\"approved\": true}")
                .andExpect(status().isOk());
        return id;
    }

    protected static String listingJson() {
        return """
                {"title": "Appartement à Maârif", "description": "Proche du tramway et des commerces.",
                 "city": "Casablanca", "district": "Maârif", "latitude": 33.58361, "longitude": -7.63672,
                 "price": 4500, "propertyType": "APARTMENT",
                 "rentalType": "LONG_TERM", "bedrooms": 2, "bathrooms": 1, "area": 80, "furnished": false}
                """;
    }

    protected void setStatus(Member member, UserStatus status) {
        jdbc.update("UPDATE users SET status = ? WHERE keycloak_id = ?", status.name(), member.subject());
    }

    /** Runs the calls at the same moment on real threads and returns their HTTP statuses. */
    protected static List<Integer> together(List<Callable<ResultActions>> calls) throws Exception {
        CountDownLatch start = new CountDownLatch(1);
        List<Future<Integer>> results = new ArrayList<>();
        try (ExecutorService pool = Executors.newFixedThreadPool(calls.size())) {
            for (Callable<ResultActions> call : calls) {
                results.add(pool.submit(() -> {
                    start.await();
                    return call.call().andReturn().getResponse().getStatus();
                }));
            }
            start.countDown();
            List<Integer> statuses = new ArrayList<>();
            for (Future<Integer> result : results) {
                statuses.add(result.get());
            }
            return statuses;
        }
    }
}
