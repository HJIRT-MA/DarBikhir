package com.darbikhir.verification.service;

import com.darbikhir.common.exception.BadRequestException;
import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.config.AppProperties;
import com.darbikhir.notification.entity.NotificationType;
import com.darbikhir.notification.service.NotificationService;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.service.UserService;
import com.darbikhir.verification.dto.AdminApplicationResponse;
import com.darbikhir.verification.dto.ApplicationDecisionRequest;
import com.darbikhir.verification.dto.DocumentFile;
import com.darbikhir.verification.dto.RevocationRequest;
import com.darbikhir.verification.entity.ApplicationStatus;
import com.darbikhir.verification.entity.SemsarApplication;
import com.darbikhir.verification.repository.SemsarApplicationRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Duration;
import java.util.UUID;

/** What administrators do with the applications. Drafts do not exist for them. */
@Service
public class SemsarDecisionService {

    private static final Logger log = LoggerFactory.getLogger(SemsarDecisionService.class);

    private final SemsarApplicationRepository applicationRepository;
    private final SemsarApplicationService applicationService;
    private final UserService userService;
    private final NotificationService notificationService;
    private final Duration retention;

    public SemsarDecisionService(
            SemsarApplicationRepository applicationRepository,
            SemsarApplicationService applicationService,
            UserService userService,
            NotificationService notificationService,
            AppProperties properties) {
        this.applicationRepository = applicationRepository;
        this.applicationService = applicationService;
        this.userService = userService;
        this.notificationService = notificationService;
        this.retention = properties.getVerification().getDocumentRetention();
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminApplicationResponse> list(ApplicationStatus status, int page, int size) {
        if (status == ApplicationStatus.DRAFT) {
            throw new BadRequestException("Drafts are private");
        }
        return PageResponse.from(
                applicationRepository.findByStatus(status, PageRequest.of(page, size)),
                AdminApplicationResponse::from);
    }

    @Transactional
    public DocumentFile readDocument(UUID applicationId, UUID documentId, Jwt jwt) {
        UUID adminId = userService.requireActiveUser(jwt).getId();
        DocumentFile file = applicationRepository.findById(applicationId)
                .filter(application -> application.getStatus() != ApplicationStatus.DRAFT)
                .flatMap(application -> applicationService.findFile(application, documentId))
                .orElseThrow(() -> new ResourceNotFoundException("Document not found"));
        log.info("SECURITY_AUDIT event=SEMSAR_DOCUMENT_READ adminId={} applicationId={} documentId={}",
                adminId, applicationId, documentId);
        return file;
    }

    @Transactional
    public AdminApplicationResponse decide(UUID applicationId, ApplicationDecisionRequest request, Jwt jwt) {
        UUID adminId = userService.requireActiveUser(jwt).getId();
        boolean approved = request.approved();
        if (!approved && !StringUtils.hasText(request.reason())) {
            throw new BadRequestException("A reason is required to refuse an application");
        }
        SemsarApplication application = lockSubmitted(applicationId, adminId);
        if (application.getStatus() != ApplicationStatus.PENDING) {
            throw new ConflictException("This application has already been settled");
        }
        User applicant = application.getApplicant();
        if (approved && applicant.getStatus() != UserStatus.ACTIVE) {
            throw new BusinessRuleException("This account is suspended");
        }

        application.decide(adminId, approved ? null : request.reason().trim(), retention);
        applicationRepository.saveAndFlush(application);
        if (approved) {
            userService.grantSemsarRole(applicant.getId());
        }
        notificationService.notifyAboutAccount(
                approved ? NotificationType.SEMSAR_APPROVED : NotificationType.SEMSAR_REFUSED, applicant);
        log.info("SECURITY_AUDIT event={} adminId={} applicationId={} userId={}",
                approved ? "SEMSAR_APPROVED" : "SEMSAR_REFUSED", adminId, applicationId, applicant.getId());
        return AdminApplicationResponse.from(application);
    }

    @Transactional
    public AdminApplicationResponse revoke(UUID applicationId, RevocationRequest request, Jwt jwt) {
        UUID adminId = userService.requireActiveUser(jwt).getId();
        SemsarApplication application = lockSubmitted(applicationId, adminId);
        if (application.getStatus() != ApplicationStatus.APPROVED) {
            throw new ConflictException("This application is not approved");
        }
        User semsar = application.getApplicant();
        application.revoke(adminId, request.reason().trim());
        applicationRepository.saveAndFlush(application);
        userService.revokeSemsarRole(semsar.getId());
        notificationService.notifyAboutAccount(NotificationType.SEMSAR_REVOKED, semsar);
        log.info("SECURITY_AUDIT event=SEMSAR_REVOKED adminId={} applicationId={} userId={}",
                adminId, applicationId, semsar.getId());
        return AdminApplicationResponse.from(application);
    }

    /** Two decisions about the same application are handled one after the other. */
    private SemsarApplication lockSubmitted(UUID applicationId, UUID adminId) {
        SemsarApplication application = applicationRepository.findLocked(applicationId)
                .filter(found -> found.getStatus() != ApplicationStatus.DRAFT)
                .orElseThrow(() -> new ResourceNotFoundException("Application not found"));
        if (application.isFrom(adminId)) {
            throw new BusinessRuleException("Administrators cannot decide on their own application");
        }
        return application;
    }
}
