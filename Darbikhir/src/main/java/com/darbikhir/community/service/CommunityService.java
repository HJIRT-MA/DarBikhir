package com.darbikhir.community.service;

import com.darbikhir.common.exception.BadRequestException;
import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ConflictException;
import com.darbikhir.common.exception.ForbiddenOperationException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.limit.MemberAction;
import com.darbikhir.common.limit.MemberRateLimiter;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.common.text.PlainText;
import com.darbikhir.common.text.SearchText;
import com.darbikhir.community.dto.CommunityMemberResponse;
import com.darbikhir.community.dto.CommunityRequest;
import com.darbikhir.community.dto.CommunityResponse;
import com.darbikhir.community.dto.CommunityUpdateRequest;
import com.darbikhir.community.entity.Community;
import com.darbikhir.community.entity.CommunityMember;
import com.darbikhir.community.entity.CommunityRole;
import com.darbikhir.community.repository.CommunityBanRepository;
import com.darbikhir.community.repository.CommunityMemberRepository;
import com.darbikhir.community.repository.CommunityRepository;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.Limit;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/** Communities, their members and their moderators. */
@Service
public class CommunityService {

    private static final Logger log = LoggerFactory.getLogger(CommunityService.class);
    private static final int MAX_RESULTS = 100;
    private static final int MAX_SLUG_LENGTH = 34;
    /** Words that already have a meaning in the addresses. */
    private static final Set<String> RESERVED_SLUGS = Set.of("joined", "new", "create", "edit", "search");

    private final CommunityRepository communityRepository;
    private final CommunityMemberRepository memberRepository;
    private final CommunityBanRepository banRepository;
    private final CommunityAccess access;
    private final UserService userService;
    private final MemberRateLimiter rateLimiter;

    public CommunityService(
            CommunityRepository communityRepository,
            CommunityMemberRepository memberRepository,
            CommunityBanRepository banRepository,
            CommunityAccess access,
            UserService userService,
            MemberRateLimiter rateLimiter) {
        this.communityRepository = communityRepository;
        this.memberRepository = memberRepository;
        this.banRepository = banRepository;
        this.access = access;
        this.userService = userService;
        this.rateLimiter = rateLimiter;
    }

    // --- Public reading: the token is optional ---

    @Transactional(readOnly = true)
    public List<CommunityResponse> search(String text, Jwt jwt) {
        // The key only holds letters and digits, so it contains no LIKE wildcard.
        return toResponses(
                communityRepository.search("%" + keyOf(text) + "%", Limit.of(MAX_RESULTS)),
                userService.viewerId(jwt));
    }

    @Transactional(readOnly = true)
    public CommunityResponse get(String slug, Jwt jwt) {
        return toResponse(access.requireCommunity(slug), userService.viewerId(jwt));
    }

    @Transactional(readOnly = true)
    public List<CommunityMemberResponse> listModerators(String slug) {
        access.requireCommunity(slug);
        return memberRepository.findModerators(slug).stream().map(CommunityMemberResponse::from).toList();
    }

    // --- Members ---

    @Transactional
    public List<CommunityResponse> listJoined(Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return toResponses(communityRepository.findJoined(userId), userId);
    }

    @Transactional
    public CommunityResponse join(String slug, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        Community community = access.requireCommunity(slug);
        access.requireNotBanned(slug, userId);
        memberRepository.insertIfAbsent(slug, userId, CommunityRole.MEMBER.name(), Instant.now());
        return toResponse(community, userId);
    }

    @Transactional
    public CommunityResponse leave(String slug, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        Community community = access.requireCommunity(slug);
        memberRepository.remove(slug, userId);
        return toResponse(community, userId);
    }

    /** The creator becomes the first moderator. */
    @Transactional
    public CommunityResponse create(CommunityRequest request, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        String name = PlainText.cleanLine(request.name());
        String key = keyOf(name);
        if (key.length() < 3) {
            throw new BadRequestException("Name must contain at least 3 letters or digits");
        }
        if (communityRepository.existsByNameKey(key)) {
            throw new ConflictException("A community with this name already exists");
        }
        rateLimiter.acquire(userId, MemberAction.COMMUNITY);
        Community community = new Community(freeSlug(name), request.kind(), name, key, userId);
        community.describe(PlainText.require(request.description(), "Description"), PlainText.clean(request.rules()));
        // If the same name arrives twice at once, the unique name_key refuses the second one (409).
        Community saved = communityRepository.saveAndFlush(community);
        memberRepository.insertIfAbsent(saved.getSlug(), userId, CommunityRole.MODERATOR.name(), Instant.now());
        log.info("SECURITY_AUDIT event=COMMUNITY_CREATED userId={} community={}", userId, saved.getSlug());
        return toResponse(saved, userId);
    }

    // --- Moderators ---

    @Transactional
    public CommunityResponse update(String slug, CommunityUpdateRequest request, Jwt jwt) {
        UUID userId = access.requireModerator(slug, jwt).getId();
        Community community = access.requireCommunity(slug);
        community.describe(PlainText.require(request.description(), "Description"), PlainText.clean(request.rules()));
        log.info("SECURITY_AUDIT event=COMMUNITY_EDITED userId={} community={}", userId, slug);
        return toResponse(community, userId);
    }

    @Transactional
    public PageResponse<CommunityMemberResponse> listMembers(String slug, int page, int size, Jwt jwt) {
        access.requireModerator(slug, jwt);
        return PageResponse.from(
                memberRepository.findActive(slug, PageRequest.of(page, size)), CommunityMemberResponse::from);
    }

    @Transactional
    public void addModerator(String slug, UUID memberId, Jwt jwt) {
        UUID userId = access.requireModerator(slug, jwt).getId();
        if (memberRepository.setRole(slug, memberId, CommunityRole.MODERATOR) == 0) {
            throw new BusinessRuleException("Only a member of the community can become a moderator");
        }
        log.info("SECURITY_AUDIT event=COMMUNITY_MODERATOR_ADDED userId={} community={} memberId={}",
                userId, slug, memberId);
    }

    /** Only the creator or an administrator removes a moderator; anyone can give up their own role. */
    @Transactional
    public void removeModerator(String slug, UUID memberId, Jwt jwt) {
        UUID userId = access.requireModerator(slug, jwt).getId();
        Community community = access.requireCommunity(slug);
        boolean creatorRemovesAnother = community.isCreatedBy(userId);
        if (!memberId.equals(userId) && !creatorRemovesAnother && !access.callerIsAdmin()) {
            throw new ForbiddenOperationException("Only the creator of the community can remove a moderator");
        }
        if (memberRepository.setRole(slug, memberId, CommunityRole.MEMBER) == 0) {
            throw new ResourceNotFoundException("Member not found");
        }
        log.info("SECURITY_AUDIT event=COMMUNITY_MODERATOR_REMOVED userId={} community={} memberId={}",
                userId, slug, memberId);
    }

    // --- Names ---

    /** "Hay Hassani, Casablanca" and "hay-hassani casablanca" give the same key. */
    static String keyOf(String name) {
        return SearchText.normalize(name).replaceAll("[^\\p{L}\\p{N}]", "");
    }

    private String freeSlug(String name) {
        String slug = SearchText.normalize(name).replaceAll("[^a-z0-9]+", "-").replaceAll("^-|-$", "");
        if (slug.length() > MAX_SLUG_LENGTH) {
            slug = slug.substring(0, MAX_SLUG_LENGTH).replaceAll("-$", "");
        }
        if (slug.length() < 2) {
            // An Arabic name has no Latin letter.
            slug = "c-" + UUID.randomUUID().toString().substring(0, 8);
        }
        String candidate = slug;
        for (int i = 2; RESERVED_SLUGS.contains(candidate) || communityRepository.existsById(candidate); i++) {
            candidate = slug + "-" + i;
        }
        return candidate;
    }

    // --- Mapping ---

    private CommunityResponse toResponse(Community community, UUID viewerId) {
        return toResponses(List.of(community), viewerId).get(0);
    }

    private List<CommunityResponse> toResponses(List<Community> communities, UUID viewerId) {
        if (communities.isEmpty()) {
            return List.of();
        }
        List<String> slugs = communities.stream().map(Community::getSlug).toList();
        Map<String, Long> counts = memberRepository.count(slugs).stream().collect(Collectors.toMap(
                CommunityMemberRepository.MemberCount::getSlug, CommunityMemberRepository.MemberCount::getTotal));
        Set<String> joined = memberRepository.findByUserIdAndCommunitySlugIn(viewerId, slugs).stream()
                .map(CommunityMember::getCommunitySlug)
                .collect(Collectors.toSet());
        Set<String> moderated = access.moderatedBy(viewerId, slugs);
        Set<String> banned = banRepository.findSlugs(viewerId, slugs);
        return communities.stream()
                .map(community -> CommunityResponse.from(
                        community,
                        counts.getOrDefault(community.getSlug(), 0L),
                        joined.contains(community.getSlug()),
                        moderated.contains(community.getSlug()),
                        banned.contains(community.getSlug())))
                .toList();
    }
}
