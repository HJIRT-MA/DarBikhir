package com.darbikhir.listing.service;

import com.darbikhir.common.exception.BusinessRuleException;
import com.darbikhir.common.exception.ResourceNotFoundException;
import com.darbikhir.common.response.PageResponse;
import com.darbikhir.common.storage.FileStorageService;
import com.darbikhir.common.storage.PhotoProcessor;
import com.darbikhir.listing.dto.ListingRequest;
import com.darbikhir.listing.dto.ListingResponse;
import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.entity.ListingImage;
import com.darbikhir.listing.entity.ListingStatus;
import com.darbikhir.listing.repository.ListingRepository;
import com.darbikhir.listing.repository.ListingSpecifications;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import com.darbikhir.user.repository.UserRepository;
import com.darbikhir.user.service.UserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.io.Resource;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
public class ListingService {

    public static final int MAX_IMAGES = 8;

    private static final Logger log = LoggerFactory.getLogger(ListingService.class);
    private static final String IMAGE_FOLDER = "listings";

    private final ListingRepository listingRepository;
    private final UserRepository userRepository;
    private final UserService userService;
    private final FileStorageService fileStorage;
    private final PhotoProcessor photoProcessor;

    public ListingService(
            ListingRepository listingRepository,
            UserRepository userRepository,
            UserService userService,
            FileStorageService fileStorage,
            PhotoProcessor photoProcessor) {
        this.listingRepository = listingRepository;
        this.userRepository = userRepository;
        this.userService = userService;
        this.fileStorage = fileStorage;
        this.photoProcessor = photoProcessor;
    }

    // --- Public browsing: the token is optional ---

    @Transactional(readOnly = true)
    public PageResponse<ListingResponse> search(ListingSearchRequest search, Jwt jwt) {
        Page<Listing> page = listingRepository.findAll(
                ListingSpecifications.visibleMatching(search), search.toPageable());
        return toPageResponse(page, viewerId(jwt));
    }

    @Transactional(readOnly = true)
    public ListingResponse get(UUID listingId, Jwt jwt) {
        UUID viewerId = viewerId(jwt);
        Listing listing = requireReadable(listingId, viewerId);
        boolean favorite = viewerId != null
                && !listingRepository.findFavoriteIds(viewerId, List.of(listingId)).isEmpty();
        return ListingResponse.from(listing, viewerId, favorite);
    }

    @Transactional(readOnly = true)
    public ListingPhoto getImage(UUID listingId, UUID imageId, Jwt jwt) {
        Listing listing = requireReadable(listingId, viewerId(jwt));
        ListingImage image = requireImage(listing, imageId);
        return new ListingPhoto(
                fileStorage.load(image.getStorageKey()), image.getContentType(), listing.isPublished());
    }

    // --- Owner space ---

    @Transactional
    public PageResponse<ListingResponse> listMine(Jwt jwt, int page, int size) {
        User owner = userService.requireActiveUser(jwt);
        return toPageResponse(
                listingRepository.findByOwnerIdOrderByUpdatedAtDescIdAsc(owner.getId(), PageRequest.of(page, size)),
                owner.getId());
    }

    @Transactional
    public ListingResponse create(ListingRequest request, Jwt jwt) {
        User owner = userService.requireActiveUser(jwt);
        Listing listing = new Listing(owner);
        apply(request, listing);
        listingRepository.saveAndFlush(listing);
        return ListingResponse.from(listing, owner.getId(), false);
    }

    @Transactional
    public ListingResponse update(UUID listingId, ListingRequest request, Jwt jwt) {
        Listing listing = requireOwned(listingId, jwt);
        apply(request, listing);
        return saved(listing);
    }

    @Transactional
    public ListingResponse publish(UUID listingId, Jwt jwt) {
        Listing listing = requireOwned(listingId, jwt);
        if (listing.getImages().isEmpty()) {
            throw new BusinessRuleException("At least one photo is required to publish a listing");
        }
        if (!listing.isPublished()) {
            ListingStatus previous = listing.getStatus();
            listing.publish();
            auditStatusChange(listing, previous);
        }
        return saved(listing);
    }

    @Transactional
    public ListingResponse archive(UUID listingId, Jwt jwt) {
        Listing listing = requireOwned(listingId, jwt);
        if (listing.getStatus() != ListingStatus.ARCHIVED) {
            ListingStatus previous = listing.getStatus();
            listing.archive();
            auditStatusChange(listing, previous);
        }
        return saved(listing);
    }

    @Transactional
    public ListingResponse addImage(UUID listingId, byte[] upload, Jwt jwt) {
        Listing listing = requireOwned(listingId, jwt);
        if (listing.getImages().size() >= MAX_IMAGES) {
            throw new BusinessRuleException("A listing cannot have more than " + MAX_IMAGES + " photos");
        }
        byte[] photo = photoProcessor.toCleanJpeg(upload);
        String storageKey = fileStorage.store(photo, IMAGE_FOLDER, PhotoProcessor.EXTENSION);
        listing.addImage(storageKey, PhotoProcessor.CONTENT_TYPE, photo.length);
        return saved(listing);
    }

    @Transactional
    public ListingResponse removeImage(UUID listingId, UUID imageId, Jwt jwt) {
        Listing listing = requireOwned(listingId, jwt);
        ListingImage image = requireImage(listing, imageId);
        if (listing.isPublished() && listing.getImages().size() == 1) {
            throw new BusinessRuleException("A published listing must keep at least one photo");
        }
        listing.removeImage(image);
        fileStorage.delete(image.getStorageKey());
        return saved(listing);
    }

    // --- Favorites ---

    @Transactional
    public PageResponse<ListingResponse> listFavorites(Jwt jwt, int page, int size) {
        User user = userService.requireActiveUser(jwt);
        return PageResponse.from(
                listingRepository.findVisibleFavorites(user.getId(), PageRequest.of(page, size)),
                listing -> ListingResponse.from(listing, user.getId(), true));
    }

    @Transactional
    public void addFavorite(UUID listingId, Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        requireReadable(listingId, user.getId());
        listingRepository.addFavorite(user.getId(), listingId, Instant.now());
    }

    @Transactional
    public void removeFavorite(UUID listingId, Jwt jwt) {
        User user = userService.requireActiveUser(jwt);
        listingRepository.removeFavorite(user.getId(), listingId);
    }

    // --- Access rules ---

    /** Visitors see published listings of active owners; owners also see their own drafts and archives. */
    private Listing requireReadable(UUID listingId, UUID viewerId) {
        return listingRepository.findWithOwnerById(listingId)
                .filter(listing -> isVisibleToEveryone(listing) || listing.getOwner().getId().equals(viewerId))
                .orElseThrow(ListingService::notFound);
    }

    /** Another user's listing is reported as missing, so that private drafts cannot be discovered. */
    private Listing requireOwned(UUID listingId, Jwt jwt) {
        UUID userId = userService.requireActiveUser(jwt).getId();
        return listingRepository.findWithOwnerById(listingId)
                .filter(listing -> listing.getOwner().getId().equals(userId))
                .orElseThrow(ListingService::notFound);
    }

    private static boolean isVisibleToEveryone(Listing listing) {
        return listing.isPublished() && listing.getOwner().getStatus() == UserStatus.ACTIVE;
    }

    private static ListingImage requireImage(Listing listing, UUID imageId) {
        return listing.getImages().stream()
                .filter(image -> image.getId().equals(imageId))
                .findFirst()
                .orElseThrow(() -> new ResourceNotFoundException("Photo not found"));
    }

    private static ResourceNotFoundException notFound() {
        return new ResourceNotFoundException("Listing not found");
    }

    private UUID viewerId(Jwt jwt) {
        return jwt == null ? null : userRepository.findByKeycloakId(jwt.getSubject()).map(User::getId).orElse(null);
    }

    // --- Mapping ---

    private static void apply(ListingRequest request, Listing listing) {
        listing.setTitle(request.title().trim());
        listing.setDescription(request.description().trim());
        listing.setCity(request.city().trim());
        listing.setDistrict(request.district().trim());
        listing.setAddress(StringUtils.hasText(request.address()) ? request.address().trim() : null);
        listing.setPrice(request.price());
        listing.setPropertyType(request.propertyType());
        listing.setRentalType(request.rentalType());
        listing.setBedrooms(request.bedrooms());
        listing.setBathrooms(request.bathrooms());
        listing.setArea(request.area());
        listing.setFurnished(request.furnished());
        listing.setAvailableFrom(request.availableFrom());
        listing.replaceFeatures(request.features() == null ? Set.of() : request.features());
    }

    /** Flushes first, so that generated ids and dates are present in the response. */
    private ListingResponse saved(Listing listing) {
        listingRepository.flush();
        return ListingResponse.from(listing, listing.getOwner().getId(), false);
    }

    private PageResponse<ListingResponse> toPageResponse(Page<Listing> page, UUID viewerId) {
        Set<UUID> favorites = viewerId == null || page.isEmpty()
                ? Set.of()
                : listingRepository.findFavoriteIds(viewerId, page.map(Listing::getId).getContent());
        return PageResponse.from(page, listing ->
                ListingResponse.from(listing, viewerId, favorites.contains(listing.getId())));
    }

    private static void auditStatusChange(Listing listing, ListingStatus previous) {
        log.info("SECURITY_AUDIT event=LISTING_STATUS_CHANGED listingId={} userId={} from={} to={}",
                listing.getId(), listing.getOwner().getId(), previous, listing.getStatus());
    }

    public record ListingPhoto(Resource resource, String contentType, boolean publiclyVisible) {
    }
}
