package com.darbikhir.pro.service;

import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.pro.dto.ProfessionalProfileRequest;
import com.darbikhir.pro.dto.ProfessionalProfileResponse;
import com.darbikhir.pro.dto.SemsarPageResponse;
import com.darbikhir.pro.entity.ProfessionalProfile;
import com.darbikhir.pro.repository.ProfessionalProfileRepository;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.repository.UserRepository;
import com.darbikhir.user.service.UserService;
import com.darbikhir.verification.entity.SemsarApplication;
import com.darbikhir.verification.repository.SemsarApplicationRepository;
import org.springframework.data.domain.Limit;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

@Service
public class ProfessionalProfileService {

    private final ProfessionalProfileRepository profileRepository;
    private final SemsarApplicationRepository applicationRepository;
    private final ListingRepository listingRepository;
    private final UserRepository userRepository;
    private final UserService userService;

    public ProfessionalProfileService(
            ProfessionalProfileRepository profileRepository,
            SemsarApplicationRepository applicationRepository,
            ListingRepository listingRepository,
            UserRepository userRepository,
            UserService userService) {
        this.profileRepository = profileRepository;
        this.applicationRepository = applicationRepository;
        this.listingRepository = listingRepository;
        this.userRepository = userRepository;
        this.userService = userService;
    }

    @Transactional
    public ProfessionalProfileResponse getMine(Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        return describe(user, profileRepository.findById(user.getId()).orElse(null));
    }

    @Transactional
    public ProfessionalProfileResponse updateMine(ProfessionalProfileRequest request, Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        profileRepository.insertIfAbsent(user.getId(), Instant.now());
        ProfessionalProfile profile = profileRepository.findById(user.getId())
                .orElseThrow(() -> new IllegalStateException("Professional profile could not be created"));
        profile.update(
                StringUtils.hasText(request.agencyName()) ? request.agencyName().trim() : null,
                request.activityZone().trim(),
                request.presentation().trim());
        return describe(user, profile);
    }

    /** Exists only while the semsar is verified and active. */
    @Transactional(readOnly = true)
    public SemsarPageResponse getPublicPage(UUID userId) {
        User semsar = userRepository.findById(userId)
                .filter(user -> user.getStatus() == UserStatus.ACTIVE && user.isVerifiedSemsar())
                .orElseThrow(ProfessionalProfileService::notFound);
        SemsarApplication approval = applicationRepository.findApprovals(userId, Limit.of(1)).stream()
                .findFirst()
                .orElseThrow(ProfessionalProfileService::notFound);
        Optional<ProfessionalProfile> profile = profileRepository.findById(userId);
        return new SemsarPageResponse(
                userId,
                semsar.getFullName(),
                semsar.getCity(),
                profile.map(ProfessionalProfile::getAgencyName).orElse(null),
                profile.map(ProfessionalProfile::getActivityZone).orElse(null),
                profile.map(ProfessionalProfile::getPresentation).orElse(null),
                approval.getDecidedAt(),
                approval.getProofType(),
                listingRepository.countVisibleByOwner(userId));
    }

    private static ProfessionalProfileResponse describe(User user, ProfessionalProfile profile) {
        return new ProfessionalProfileResponse(
                user.getId(),
                profile == null ? null : profile.getAgencyName(),
                profile == null ? null : profile.getActivityZone(),
                profile == null ? null : profile.getPresentation(),
                user.isVerifiedSemsar());
    }

    private static ResourceNotFoundException notFound() {
        return new ResourceNotFoundException("Semsar not found");
    }
}
