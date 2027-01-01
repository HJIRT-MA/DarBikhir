package com.darbikhir.crm.service;

import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.crm.dto.DashboardResponse;
import com.darbikhir.crm.dto.ProspectRequest;
import com.darbikhir.crm.dto.ProspectResponse;
import com.darbikhir.crm.entity.Prospect;
import com.darbikhir.crm.entity.ProspectStage;
import com.darbikhir.crm.repository.ProspectRepository;
import com.darbikhir.deal.repository.ConversationRepository;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.user.service.UserService;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.EnumMap;
import java.util.Map;
import java.util.UUID;

@Service
public class ProspectService {

    private final ProspectRepository prospectRepository;
    private final ListingRepository listingRepository;
    private final ConversationRepository conversationRepository;
    private final UserService userService;

    public ProspectService(
            ProspectRepository prospectRepository,
            ListingRepository listingRepository,
            ConversationRepository conversationRepository,
            UserService userService) {
        this.prospectRepository = prospectRepository;
        this.listingRepository = listingRepository;
        this.conversationRepository = conversationRepository;
        this.userService = userService;
    }

    @Transactional
    public PageResponse<ProspectResponse> list(ProspectStage stage, int page, int size, Jwt jwt) {
        return PageResponse.from(
                prospectRepository.findMine(semsarId(jwt), stage, PageRequest.of(page, size)),
                ProspectResponse::from);
    }

    @Transactional
    public ProspectResponse get(UUID prospectId, Jwt jwt) {
        return ProspectResponse.from(requireOwn(prospectId, semsarId(jwt)));
    }

    @Transactional
    public ProspectResponse create(ProspectRequest request, Jwt jwt) {
        UUID semsarId = semsarId(jwt);
        return save(new Prospect(semsarId), request, semsarId);
    }

    @Transactional
    public ProspectResponse update(UUID prospectId, ProspectRequest request, Jwt jwt) {
        UUID semsarId = semsarId(jwt);
        return save(requireOwn(prospectId, semsarId), request, semsarId);
    }

    /** Every move is allowed: a semsar can correct a mistake. */
    @Transactional
    public ProspectResponse moveTo(UUID prospectId, ProspectStage stage, Jwt jwt) {
        Prospect prospect = requireOwn(prospectId, semsarId(jwt));
        prospect.moveTo(stage);
        return ProspectResponse.from(prospect);
    }

    @Transactional
    public void delete(UUID prospectId, Jwt jwt) {
        prospectRepository.delete(requireOwn(prospectId, semsarId(jwt)));
    }

    @Transactional
    public DashboardResponse dashboard(Jwt jwt) {
        UUID semsarId = semsarId(jwt);
        Map<ProspectStage, Long> prospects = new EnumMap<>(ProspectStage.class);
        for (ProspectStage stage : ProspectStage.values()) {
            prospects.put(stage, 0L);
        }
        prospectRepository.countByStage(semsarId).forEach(count -> prospects.put(count.getStage(), count.getTotal()));
        return new DashboardResponse(prospects, listingRepository.countVisibleByOwner(semsarId));
    }

    private ProspectResponse save(Prospect prospect, ProspectRequest request, UUID semsarId) {
        prospect.update(
                request.name().trim(),
                trimToNull(request.phone()),
                trimToNull(request.notes()),
                request.listingId() == null ? null : requireOwnListing(request.listingId(), semsarId),
                request.conversationId() == null ? null : requireParticipation(request.conversationId(), semsarId));
        return ProspectResponse.from(prospectRepository.saveAndFlush(prospect));
    }

    private UUID semsarId(Jwt jwt) {
        return userService.requireActiveUser(jwt).getId();
    }

    private Prospect requireOwn(UUID prospectId, UUID semsarId) {
        return prospectRepository.findByIdAndSemsarId(prospectId, semsarId)
                .orElseThrow(() -> new ResourceNotFoundException("Prospect not found"));
    }

    private Listing requireOwnListing(UUID listingId, UUID semsarId) {
        return listingRepository.findWithOwnerById(listingId)
                .filter(listing -> listing.isOwnedBy(semsarId))
                .orElseThrow(() -> new ResourceNotFoundException("Listing not found"));
    }

    private UUID requireParticipation(UUID conversationId, UUID semsarId) {
        return conversationRepository.findById(conversationId)
                .filter(conversation -> conversation.hasParticipant(semsarId))
                .orElseThrow(() -> new ResourceNotFoundException("Conversation not found"))
                .getId();
    }

    private static String trimToNull(String text) {
        return StringUtils.hasText(text) ? text.trim() : null;
    }
}
