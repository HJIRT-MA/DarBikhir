package com.darbikhir.verification.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.storage.DocumentProcessor;
import com.darbikhir.common.storage.FileStorageService;
import com.darbikhir.config.AppProperties;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import com.darbikhir.verification.dto.ApplicationResponse;
import com.darbikhir.verification.dto.DocumentFile;
import com.darbikhir.verification.dto.MyApplicationResponse;
import com.darbikhir.verification.dto.SubmitRequest;
import com.darbikhir.verification.entity.ApplicationStatus;
import com.darbikhir.verification.entity.DocumentKind;
import com.darbikhir.verification.entity.SemsarApplication;
import com.darbikhir.verification.repository.SemsarApplicationRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.Limit;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** What applicants do with their own application, and the deletion of the files. */
@Service
public class SemsarApplicationService {

    /** Separate from the photos of the listings. */
    private static final String DOCUMENT_FOLDER = "verification-documents";

    private static final Logger log = LoggerFactory.getLogger(SemsarApplicationService.class);

    private final SemsarApplicationRepository applicationRepository;
    private final DocumentProcessor documentProcessor;
    private final FileStorageService fileStorage;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;
    private final Duration retention;

    public SemsarApplicationService(
            SemsarApplicationRepository applicationRepository,
            DocumentProcessor documentProcessor,
            FileStorageService fileStorage,
            UserService userService,
            MemberRateLimiter rateLimiter,
            AppProperties properties) {
        this.applicationRepository = applicationRepository;
        this.documentProcessor = documentProcessor;
        this.fileStorage = fileStorage;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
        this.retention = properties.getVerification().getDocumentRetention();
    }

    @Transactional
    public MyApplicationResponse getMine(Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        Optional<SemsarApplication> latest =
                applicationRepository.findLatest(user.getId(), Limit.of(1)).stream().findFirst();
        boolean canApply = !user.isVerifiedSemsar() && latest.filter(SemsarApplication::isOpen).isEmpty();
        return new MyApplicationResponse(
                latest.map(ApplicationResponse::from).orElse(null), canApply, retention.toDays());
    }

    @Transactional
    public ApplicationResponse start(Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        requireNotVerified(user);
        if (applicationRepository.existsByOpenKey(user.getId())) {
            throw new ConflictException("An application is already open");
        }
        // If two requests arrive together, the unique open_key refuses the second one (409).
        return ApplicationResponse.from(applicationRepository.saveAndFlush(new SemsarApplication(user)));
    }

    @Transactional
    public ApplicationResponse putDocument(UUID applicationId, DocumentKind kind, byte[] upload, Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        SemsarApplication application = lockOwn(applicationId, user);
        requireDraft(application);
        rateLimiter.acquire(user.getId(), MemberAction.DOCUMENT);

        DocumentProcessor.Document document = documentProcessor.process(upload);
        String storageKey = fileStorage.store(document.content(), DOCUMENT_FOLDER, document.extension());
        application.putDocument(kind, storageKey, document.contentType()).ifPresent(fileStorage::delete);
        return ApplicationResponse.from(applicationRepository.saveAndFlush(application));
    }

    @Transactional
    public DocumentFile readOwnDocument(UUID applicationId, UUID documentId, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return applicationRepository.findById(applicationId)
                .filter(application -> application.isFrom(userId))
                .flatMap(application -> findFile(application, documentId))
                .orElseThrow(() -> new ResourceNotFoundException("Document not found"));
    }

    @Transactional
    public ApplicationResponse submit(UUID applicationId, SubmitRequest request, Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        SemsarApplication application = lockOwn(applicationId, user);
        requireDraft(application);
        requireNotVerified(user);
        if (!application.isComplete()) {
            throw new BusinessRuleException("The three documents are required");
        }
        application.submit(request.proofType());
        log.info("SECURITY_AUDIT event=SEMSAR_APPLICATION_SUBMITTED applicationId={} userId={}",
                applicationId, user.getId());
        return ApplicationResponse.from(applicationRepository.saveAndFlush(application));
    }

    /** Deletes the application and its files. Impossible after the decision. */
    @Transactional
    public void cancel(UUID applicationId, Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        SemsarApplication application = lockOwn(applicationId, user);
        if (!application.isOpen()) {
            throw new ConflictException("This application has already been settled");
        }
        delete(application);
        log.info("SECURITY_AUDIT event=SEMSAR_APPLICATION_CANCELLED applicationId={} userId={}",
                applicationId, user.getId());
    }

    /**
     * Deletes the files kept long enough after a decision, and the drafts nobody touched for as long.
     *
     * @return the number of applications concerned
     */
    @Scheduled(fixedDelayString = "PT1H", initialDelayString = "PT15M")
    @Transactional
    public int purgeDocuments() {
        Instant now = Instant.now();
        List<SemsarApplication> settled = applicationRepository.findWithFilesToPurge(now);
        settled.forEach(application -> application.forgetFiles().forEach(fileStorage::delete));
        List<SemsarApplication> abandoned = applicationRepository.findAbandonedDrafts(now.minus(retention));
        abandoned.forEach(this::delete);
        int total = settled.size() + abandoned.size();
        if (total > 0) {
            log.info("SECURITY_AUDIT event=SEMSAR_DOCUMENTS_PURGED settledApplications={} abandonedDrafts={}",
                    settled.size(), abandoned.size());
        }
        return total;
    }

    Optional<DocumentFile> findFile(SemsarApplication application, UUID documentId) {
        return application.getDocuments().stream()
                .filter(document -> document.getId().equals(documentId) && document.getStorageKey() != null)
                .findFirst()
                .map(document -> new DocumentFile(
                        fileStorage.load(document.getStorageKey()), document.getContentType()));
    }

    private void delete(SemsarApplication application) {
        application.forgetFiles().forEach(fileStorage::delete);
        applicationRepository.delete(application);
    }

    private SemsarApplication lockOwn(UUID applicationId, User user) {
        return applicationRepository.findLocked(applicationId)
                .filter(application -> application.isFrom(user.getId()))
                .orElseThrow(() -> new ResourceNotFoundException("Application not found"));
    }

    private static void requireDraft(SemsarApplication application) {
        if (application.getStatus() != ApplicationStatus.DRAFT) {
            throw new ConflictException("This application has already been sent");
        }
    }

    private static void requireNotVerified(User user) {
        if (user.isVerifiedSemsar()) {
            throw new ConflictException("This member is already a verified semsar");
        }
    }
}
