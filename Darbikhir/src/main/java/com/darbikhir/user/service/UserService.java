package com.darbikhir.user.service;

import com.darbikhir.common.exception.ForbiddenOperationException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.security.SecurityUtils;
import com.darbikhir.user.dto.PublicUserProfileResponse;
import com.darbikhir.user.dto.UpdateUserProfileRequest;
import com.darbikhir.user.dto.UserProfileResponse;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.repository.UserRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Pageable;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.List;
import java.util.UUID;

@Service
public class UserService {

    private static final Logger log = LoggerFactory.getLogger(UserService.class);

    private final UserRepository userRepository;

    public UserService(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    @Transactional
    public UserProfileResponse getOrProvisionCurrentUser(Jwt jwt, List<String> roles) {
        User user = findOrCreateUser(jwt);
        return UserProfileResponse.from(user, roles);
    }

    @Transactional
    public UserProfileResponse updateCurrentUser(
            Jwt jwt, UpdateUserProfileRequest request, List<String> roles) {
        User user = requireActiveUser(jwt);
        user.setFullName(request.fullName().trim());
        user.setPhone(normalizeBlankToNull(request.phone()));
        user.setCity(normalizeBlankToNull(request.city()));
        User saved = userRepository.save(user);
        return UserProfileResponse.from(saved, roles);
    }

    @Transactional(readOnly = true)
    public PublicUserProfileResponse getPublicProfile(UUID userId) {
        User user = userRepository.findById(userId)
                .filter(u -> u.getStatus() == UserStatus.ACTIVE)
                .orElseThrow(() -> new ResourceNotFoundException("User not found"));
        return PublicUserProfileResponse.from(user);
    }

    @Transactional(readOnly = true)
    public PageResponse<UserProfileResponse> listUsers(Pageable pageable) {
        return PageResponse.from(userRepository.findAll(pageable), user -> UserProfileResponse.from(user, List.of()));
    }

    @Transactional
    public UserProfileResponse updateUserStatus(UUID userId, UserStatus status) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResourceNotFoundException("User not found"));
        user.setStatus(status);
        User saved = userRepository.save(user);
        return UserProfileResponse.from(saved, List.of());
    }

    @Transactional
    public User requireActiveUser(Jwt jwt) {
        User user = findOrCreateUser(jwt);
        if (user.getStatus() == UserStatus.SUSPENDED) {
            log.warn("SECURITY_AUDIT event=SUSPENDED_USER_BLOCKED userId={}", user.getId());
            throw new ForbiddenOperationException("Account is suspended");
        }
        return user;
    }

    @Transactional(readOnly = true)
    public User getByIdOrThrow(UUID userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new ResourceNotFoundException("User not found"));
    }

    private User findOrCreateUser(Jwt jwt) {
        String keycloakId = SecurityUtils.extractSubject(jwt);
        String tokenEmail = extractEmail(jwt);
        String tokenName = extractFullName(jwt);

        return userRepository.findByKeycloakId(keycloakId)
                .map(existing -> reconcileFromToken(existing, tokenEmail, tokenName))
                .orElseGet(() -> provisionNewUser(keycloakId, tokenName, tokenEmail));
    }

    private User reconcileFromToken(User existing, String tokenEmail, String tokenName) {
        boolean changed = false;
        if (StringUtils.hasText(tokenEmail) && !tokenEmail.equals(existing.getEmail())) {
            existing.setEmail(tokenEmail);
            changed = true;
        }
        if (!StringUtils.hasText(existing.getFullName()) && StringUtils.hasText(tokenName)) {
            existing.setFullName(tokenName);
            changed = true;
        }
        return changed ? userRepository.save(existing) : existing;
    }

    private User provisionNewUser(String keycloakId, String fullName, String email) {
        User candidate = new User(keycloakId, fullName, email);
        try {
            User saved = userRepository.saveAndFlush(candidate);
            log.info("SECURITY_AUDIT event=USER_PROVISIONED userId={}", saved.getId());
            return saved;
        } catch (DataIntegrityViolationException ex) {
            return userRepository.findByKeycloakId(keycloakId)
                    .orElseThrow(() -> ex);
        }
    }

    private String extractFullName(Jwt jwt) {
        String name = jwt.getClaimAsString("name");
        if (StringUtils.hasText(name)) {
            return truncate(name.trim(), 150);
        }
        String given = jwt.getClaimAsString("given_name");
        String family = jwt.getClaimAsString("family_name");
        String combined = ((given != null ? given : "") + " " + (family != null ? family : "")).trim();
        if (StringUtils.hasText(combined)) {
            return truncate(combined, 150);
        }
        String preferredUsername = jwt.getClaimAsString("preferred_username");
        if (StringUtils.hasText(preferredUsername)) {
            return truncate(preferredUsername.trim(), 150);
        }
        return "DarBikhir User";
    }

    private String extractEmail(Jwt jwt) {
        String email = jwt.getClaimAsString("email");
        return StringUtils.hasText(email) ? truncate(email.trim(), 255) : null;
    }

    private String normalizeBlankToNull(String value) {
        return StringUtils.hasText(value) ? value.trim() : null;
    }

    private String truncate(String value, int maxLen) {
        return value.length() <= maxLen ? value : value.substring(0, maxLen);
    }
}
