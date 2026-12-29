package com.darbikhir.community.service;

import com.darbikhir.common.exception.ForbiddenOperationException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.community.entity.Community;
import com.darbikhir.community.entity.CommunityMember;
import com.darbikhir.community.entity.CommunityRole;
import com.darbikhir.community.repository.CommunityBanRepository;
import com.darbikhir.community.repository.CommunityMemberRepository;
import com.darbikhir.community.repository.CommunityRepository;
import com.darbikhir.security.AppRole;
import com.darbikhir.security.SecurityUtils;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.service.UserService;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

import java.util.Collection;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/** Who can do what in a community. Administrators of the platform moderate every community. */
@Component
public class CommunityAccess {

    private final CommunityRepository communityRepository;
    private final CommunityMemberRepository memberRepository;
    private final CommunityBanRepository banRepository;
    private final UserService userService;

    public CommunityAccess(
            CommunityRepository communityRepository,
            CommunityMemberRepository memberRepository,
            CommunityBanRepository banRepository,
            UserService userService) {
        this.communityRepository = communityRepository;
        this.memberRepository = memberRepository;
        this.banRepository = banRepository;
        this.userService = userService;
    }

    public Community requireCommunity(String slug) {
        return communityRepository.findById(slug)
                .orElseThrow(() -> new ResourceNotFoundException("Community not found"));
    }

    /** A community is public, so the refusal is a 403 and not a 404. */
    public User requireModerator(String slug, Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        requireCommunity(slug);
        if (!callerIsAdmin()
                && !memberRepository.existsByCommunitySlugAndUserIdAndRole(slug, user.getId(), CommunityRole.MODERATOR)) {
            throw new ForbiddenOperationException("Only the moderators of this community can do this");
        }
        return user;
    }

    /** Refuses the members banned from the community. Nobody has to join it to take part. */
    public void requireNotBanned(String slug, UUID userId) {
        if (banRepository.existsByCommunitySlugAndUserId(slug, userId)) {
            throw new ForbiddenOperationException("You are banned from this community");
        }
    }

    /** @return the communities that the reader can moderate, among these ones */
    public Set<String> moderatedBy(UUID userId, Collection<String> slugs) {
        if (callerIsAdmin()) {
            return Set.copyOf(slugs);
        }
        return memberRepository.findByUserIdAndCommunitySlugIn(userId, slugs).stream()
                .filter(member -> member.getRole() == CommunityRole.MODERATOR)
                .map(CommunityMember::getCommunitySlug)
                .collect(Collectors.toSet());
    }

    public boolean callerIsAdmin() {
        return SecurityUtils.hasRole(SecurityContextHolder.getContext().getAuthentication(), AppRole.ADMIN);
    }
}
