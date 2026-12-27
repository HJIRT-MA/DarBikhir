package com.darbikhir.verification;

import com.darbikhir.support.ApiIntegrationTest;
import com.darbikhir.support.TestDocuments;
import com.darbikhir.support.TestImages;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.verification.service.SemsarApplicationService;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.http.HttpHeaders;
import org.springframework.test.web.servlet.ResultActions;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class SemsarVerificationIntegrationTests extends ApiIntegrationTest {

    private static final String MINE = "/semsar-applications/mine";

    @Autowired
    private SemsarApplicationService applicationService;

    @Value("${app.storage.local-root}")
    private Path storageRoot;

    private final Member applicant = member("Hicham Alaoui");
    private final Member stranger = member("Karim Tazi");
    private final Member admin = member("Modératrice", "ADMIN");

    @Test
    void anApprovalGrantsTheRoleAndNotifies(CapturedOutput output) throws Exception {
        read(applicant, MINE)
                .andExpect(jsonPath("$.application").value(nullValue()))
                .andExpect(jsonPath("$.canApply").value(true))
                .andExpect(jsonPath("$.retentionDays").value(30));
        read(applicant, "/listings/mine").andExpect(status().isForbidden());

        String id = submittedApplication(applicant);
        create(applicant, "/semsar-applications", null).andExpect(status().isConflict());
        read(admin, "/admin/semsar-applications?size=50")
                .andExpect(jsonPath("$.content[*].application.id", hasItem(id)));
        decide(admin, id, "{\"approved\": true}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.applicantName").value("Hicham Alaoui"))
                .andExpect(jsonPath("$.application.status").value("APPROVED"));

        read(applicant, "/users/me").andExpect(jsonPath("$.roles", hasItem("SEMSAR")));
        read(applicant, "/listings/mine").andExpect(status().isOk());
        read(applicant, MINE)
                .andExpect(jsonPath("$.application.status").value("APPROVED"))
                .andExpect(jsonPath("$.canApply").value(false));
        read(applicant, "/notifications").andExpect(jsonPath("$.content[0].type").value("SEMSAR_APPROVED"));
        create(applicant, "/semsar-applications", null).andExpect(status().isConflict());
        decide(admin, id, "{\"approved\": false, \"reason\": \"Trop tard\"}").andExpect(status().isConflict());
        assertThat(output.getOut()).contains("event=SEMSAR_APPROVED").contains("event=ROLE_GRANTED");
    }

    @Test
    void aRefusalNeedsAReasonAndAllowsANewApplication() throws Exception {
        String id = submittedApplication(applicant);
        decide(admin, id, "{\"approved\": false}").andExpect(status().isBadRequest());
        decide(admin, id, "{\"approved\": false, \"reason\": \" \"}").andExpect(status().isBadRequest());
        decide(admin, id, "{}").andExpect(status().isBadRequest());
        decide(admin, id, "{\"approved\": false, \"reason\": \"Carte illisible\"}").andExpect(status().isOk());

        read(applicant, MINE)
                .andExpect(jsonPath("$.application.status").value("REFUSED"))
                .andExpect(jsonPath("$.application.reason").value("Carte illisible"))
                .andExpect(jsonPath("$.canApply").value(true));
        read(applicant, "/users/me").andExpect(jsonPath("$.roles", not(hasItem("SEMSAR"))));
        read(applicant, "/notifications").andExpect(jsonPath("$.content[0].type").value("SEMSAR_REFUSED"));

        String second = submittedApplication(applicant);
        assertThat(second).isNotEqualTo(id);
        read(applicant, MINE).andExpect(jsonPath("$.application.id").value(second));
        decide(admin, second, "{\"approved\": true}").andExpect(status().isOk());
    }

    @Test
    void anApprovalCanBeWithdrawn() throws Exception {
        String id = verifiedSemsar(applicant, admin);
        String path = "/admin/semsar-applications/" + id + "/revocation";
        create(admin, path, "{\"reason\": \"\"}").andExpect(status().isBadRequest());
        create(applicant, path, "{\"reason\": \"Moi\"}").andExpect(status().isForbidden());
        create(admin, path, "{\"reason\": \"Activité cessée\"}").andExpect(status().isOk());
        create(admin, path, "{\"reason\": \"Encore\"}").andExpect(status().isConflict());

        read(applicant, "/users/me").andExpect(jsonPath("$.roles", not(hasItem("SEMSAR"))));
        read(applicant, "/listings/mine").andExpect(status().isForbidden());
        read(applicant, MINE)
                .andExpect(jsonPath("$.application.status").value("REVOKED"))
                .andExpect(jsonPath("$.application.reason").value("Activité cessée"))
                .andExpect(jsonPath("$.canApply").value(true));
    }

    @Test
    void anApplicationNeedsItsThreeDocuments() throws Exception {
        String id = idOf(create(applicant, "/semsar-applications", null));
        String submit = "/semsar-applications/" + id + "/submit";
        put(applicant, id, "ID_FRONT", TestDocuments.pdf("/First")).andExpect(status().isCreated());
        put(applicant, id, "ID_FRONT", TestImages.png(60, 40))
                .andExpect(jsonPath("$.documents", hasSize(1)))
                .andExpect(jsonPath("$.documents[0].contentType").value("image/jpeg"));
        assertThat(filesOf(id)).hasSize(1);
        create(applicant, submit, "{\"proofType\": \"TRADE_REGISTER\"}").andExpect(status().is(422));

        put(applicant, id, "ID_BACK", TestImages.png(60, 40)).andExpect(status().isCreated());
        put(applicant, id, "PROFESSIONAL_PROOF", TestDocuments.pdf("/Proof"))
                .andExpect(jsonPath("$.documents[*].kind", contains("ID_FRONT", "ID_BACK", "PROFESSIONAL_PROOF")));
        create(applicant, submit, "{}").andExpect(status().isBadRequest());
        create(applicant, submit, "{\"proofType\": \"TRADE_REGISTER\"}").andExpect(status().isOk());

        // Nothing changes once it is sent.
        create(applicant, submit, "{\"proofType\": \"TRADE_REGISTER\"}").andExpect(status().isConflict());
        put(applicant, id, "ID_BACK", TestImages.png(60, 40)).andExpect(status().isConflict());
    }

    @Test
    void unsafeFilesAreRefusedAndLeaveNothing() throws Exception {
        String id = idOf(create(applicant, "/semsar-applications", null));
        put(applicant, id, "ID_FRONT", TestDocuments.pdf("/S /JavaScript")).andExpect(status().isBadRequest());
        put(applicant, id, "ID_FRONT", "<html></html>".getBytes()).andExpect(status().isBadRequest());
        put(applicant, id, "PASSPORT", TestDocuments.pdf("")).andExpect(status().isBadRequest());
        read(applicant, MINE).andExpect(jsonPath("$.application.documents", hasSize(0)));
    }

    @Test
    void documentsArePrivateAndEachAdminReadingIsAudited(CapturedOutput output) throws Exception {
        String id = submittedApplication(applicant);
        String document = firstDocument(applicant);
        String own = "/semsar-applications/" + id + "/documents/" + document;
        String asAdmin = "/admin/semsar-applications/" + id + "/documents/" + document;

        read(applicant, own)
                .andExpect(status().isOk())
                .andExpect(content().contentType("application/pdf"))
                .andExpect(header().string(HttpHeaders.CACHE_CONTROL, containsString("no-store")))
                .andExpect(header().string(HttpHeaders.CONTENT_DISPOSITION, "attachment"))
                .andExpect(header().string("X-Content-Type-Options", "nosniff"));
        assertThat(output.getOut()).doesNotContain("SEMSAR_DOCUMENT_READ");
        read(admin, asAdmin).andExpect(status().isOk());
        assertThat(output.getOut()).contains("event=SEMSAR_DOCUMENT_READ").contains("documentId=" + document);

        read(VISITOR, own).andExpect(status().isUnauthorized());
        read(VISITOR, asAdmin).andExpect(status().isUnauthorized());
        read(stranger, own).andExpect(status().isNotFound());
        read(admin, own).andExpect(status().isNotFound());
        read(applicant, asAdmin).andExpect(status().isForbidden());
        read(stranger, "/admin/semsar-applications").andExpect(status().isForbidden());
        assertThat(filesOf(id)).allMatch(key -> key.startsWith("verification-documents/"));

        setStatus(applicant, UserStatus.SUSPENDED);
        read(applicant, own).andExpect(status().isForbidden());
        read(applicant, MINE).andExpect(status().isForbidden());
    }

    @Test
    void otherMembersCannotTouchAnApplication() throws Exception {
        String id = idOf(create(applicant, "/semsar-applications", null));
        String path = "/semsar-applications/" + id;
        put(stranger, id, "ID_FRONT", TestDocuments.pdf("")).andExpect(status().isNotFound());
        create(stranger, path + "/submit", "{\"proofType\": \"TRADE_REGISTER\"}").andExpect(status().isNotFound());
        remove(stranger, path).andExpect(status().isNotFound());
        create(VISITOR, "/semsar-applications", null).andExpect(status().isUnauthorized());
        // A draft does not exist for administrators.
        decide(admin, id, "{\"approved\": true}").andExpect(status().isNotFound());
        read(admin, "/admin/semsar-applications?status=DRAFT").andExpect(status().isBadRequest());
        decide(stranger, id, "{\"approved\": true}").andExpect(status().isForbidden());
    }

    @Test
    void adminsCannotDecideForThemselvesOrForASuspendedAccount() throws Exception {
        String own = submittedApplication(admin);
        decide(admin, own, "{\"approved\": true}").andExpect(status().is(422));

        String id = submittedApplication(applicant);
        setStatus(applicant, UserStatus.SUSPENDED);
        decide(admin, id, "{\"approved\": true}").andExpect(status().is(422));
        decide(admin, id, "{\"approved\": false, \"reason\": \"Compte suspendu\"}").andExpect(status().isOk());
    }

    @Test
    void cancellingDeletesTheFilesAtOnce() throws Exception {
        String id = submittedApplication(applicant);
        List<String> files = filesOf(id);
        assertThat(files).hasSize(3).allMatch(this::isStored);
        remove(applicant, "/semsar-applications/" + id).andExpect(status().isNoContent());
        assertThat(files).noneMatch(this::isStored);
        read(applicant, MINE).andExpect(jsonPath("$.application").value(nullValue()));

        String approved = verifiedSemsar(applicant, admin);
        remove(applicant, "/semsar-applications/" + approved).andExpect(status().isConflict());
    }

    @Test
    void filesAreDeletedAfterTheRetentionPeriod() throws Exception {
        String settled = verifiedSemsar(applicant, admin);
        String document = firstDocument(applicant);
        String waiting = submittedApplication(stranger);
        Member hesitant = member("Brouillon");
        String draft = idOf(create(hesitant, "/semsar-applications", null));
        put(hesitant, draft, "ID_FRONT", TestDocuments.pdf("")).andExpect(status().isCreated());
        List<String> settledFiles = filesOf(settled);
        List<String> draftFiles = filesOf(draft);

        applicationService.purgeDocuments();
        assertThat(settledFiles).allMatch(this::isStored);
        assertThat(draftFiles).allMatch(this::isStored);

        jdbc.update("UPDATE semsar_applications SET purge_at = purge_at - INTERVAL '31' DAY WHERE id = ?",
                UUID.fromString(settled));
        jdbc.update("UPDATE semsar_applications SET updated_at = updated_at - INTERVAL '31' DAY WHERE id IN (?, ?)",
                UUID.fromString(draft), UUID.fromString(waiting));
        assertThat(applicationService.purgeDocuments()).isEqualTo(2);

        assertThat(settledFiles).noneMatch(this::isStored);
        assertThat(draftFiles).noneMatch(this::isStored);
        assertThat(filesOf(waiting)).hasSize(3).allMatch(this::isStored);
        read(admin, "/admin/semsar-applications/" + settled + "/documents/" + document)
                .andExpect(status().isNotFound());
        read(applicant, MINE)
                .andExpect(jsonPath("$.application.status").value("APPROVED"))
                .andExpect(jsonPath("$.application.documents[*].available", contains(false, false, false)));
        read(hesitant, MINE).andExpect(jsonPath("$.application").value(nullValue()));
        assertThat(applicationService.purgeDocuments()).isZero();
    }

    @Test
    void simultaneousDecisionsGiveOneResult() throws Exception {
        read(admin, "/users/me").andExpect(status().isOk());
        for (int round = 0; round < 5; round++) {
            Member someone = member("Candidat");
            String id = submittedApplication(someone);
            List<Integer> statuses = together(List.of(
                    () -> decide(admin, id, "{\"approved\": true}"),
                    () -> decide(admin, id, "{\"approved\": false, \"reason\": \"Non\"}"),
                    () -> decide(admin, id, "{\"approved\": true}")));
            assertThat(statuses).containsOnlyOnce(200).containsOnly(200, 409);

            String outcome = JsonPath.read(bodyOf(read(someone, MINE)), "$.application.status");
            List<String> roles = JsonPath.read(bodyOf(read(someone, "/users/me")), "$.roles");
            assertThat(roles.contains("SEMSAR")).isEqualTo(outcome.equals("APPROVED"));
        }
    }

    @Test
    void simultaneousStartsOpenOneApplication() throws Exception {
        read(applicant, "/users/me").andExpect(status().isOk());
        assertThat(together(List.of(
                () -> create(applicant, "/semsar-applications", null),
                () -> create(applicant, "/semsar-applications", null),
                () -> create(applicant, "/semsar-applications", null)))).containsOnlyOnce(201).containsOnly(201, 409);
    }

    @Test
    void uploadsAreLimited() throws Exception {
        String id = idOf(create(applicant, "/semsar-applications", null));
        for (int i = 0; i < 20; i++) {
            put(applicant, id, "ID_FRONT", TestDocuments.pdf("")).andExpect(status().isCreated());
        }
        put(applicant, id, "ID_FRONT", TestDocuments.pdf("")).andExpect(status().isTooManyRequests());
        assertThat(filesOf(id)).hasSize(1).allMatch(this::isStored);
    }

    // --- Helpers ---

    private ResultActions put(Member member, String application, String kind, byte[] content) throws Exception {
        return upload(member, "/semsar-applications/" + application + "/documents?kind=" + kind, content);
    }

    private ResultActions decide(Member member, String application, String json) throws Exception {
        return create(member, "/admin/semsar-applications/" + application + "/decision", json);
    }

    private String firstDocument(Member member) throws Exception {
        return JsonPath.read(bodyOf(read(member, MINE)), "$.application.documents[0].id");
    }

    private static String bodyOf(ResultActions result) throws Exception {
        return result.andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
    }

    private List<String> filesOf(String application) {
        return jdbc.queryForList(
                "SELECT storage_key FROM semsar_documents WHERE application_id = ? AND storage_key IS NOT NULL",
                String.class, UUID.fromString(application));
    }

    private boolean isStored(String storageKey) {
        return Files.exists(storageRoot.resolve(storageKey));
    }
}
