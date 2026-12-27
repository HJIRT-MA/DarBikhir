package com.darbikhir.verification.controller;

import com.darbikhir.verification.dto.ApplicationResponse;
import com.darbikhir.verification.dto.MyApplicationResponse;
import com.darbikhir.verification.dto.SubmitRequest;
import com.darbikhir.verification.entity.DocumentKind;
import com.darbikhir.verification.service.SemsarApplicationService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/semsar-applications")
@Tag(name = "Semsar applications", description = "Verification requested by a member, with private documents")
public class SemsarApplicationController {

    private final SemsarApplicationService applicationService;

    public SemsarApplicationController(SemsarApplicationService applicationService) {
        this.applicationService = applicationService;
    }

    @GetMapping("/mine")
    @Operation(summary = "Get the caller's open application, or the latest one")
    public MyApplicationResponse getMine(@AuthenticationPrincipal Jwt jwt) {
        return applicationService.getMine(jwt);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Start an application; one at a time")
    public ApplicationResponse start(@AuthenticationPrincipal Jwt jwt) {
        return applicationService.start(jwt);
    }

    @PostMapping(path = "/{id}/documents", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Add or replace a document (PDF, JPEG or PNG, 5 MB maximum)")
    public ApplicationResponse putDocument(
            @PathVariable UUID id,
            @RequestParam DocumentKind kind,
            @RequestPart("file") MultipartFile file,
            @AuthenticationPrincipal Jwt jwt) throws IOException {
        return applicationService.putDocument(id, kind, file.getBytes(), jwt);
    }

    @GetMapping("/{id}/documents/{documentId}")
    @Operation(summary = "Read one's own document")
    public ResponseEntity<Resource> readDocument(
            @PathVariable UUID id, @PathVariable UUID documentId, @AuthenticationPrincipal Jwt jwt) {
        return DocumentDownload.of(applicationService.readOwnDocument(id, documentId, jwt));
    }

    @PostMapping("/{id}/submit")
    @Operation(summary = "Send the application to the administrators")
    public ApplicationResponse submit(
            @PathVariable UUID id, @Valid @RequestBody SubmitRequest request, @AuthenticationPrincipal Jwt jwt) {
        return applicationService.submit(id, request, jwt);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Delete an application and its documents before the decision")
    public void cancel(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        applicationService.cancel(id, jwt);
    }
}
