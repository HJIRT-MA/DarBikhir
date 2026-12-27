package com.darbikhir.listing.controller;

import com.darbikhir.common.response.PageResponse;
import com.darbikhir.listing.dto.ListingRequest;
import com.darbikhir.listing.dto.ListingResponse;
import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.service.ListingService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import org.springdoc.core.annotations.ParameterObject;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ModelAttribute;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.time.Duration;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/listings")
@Tag(name = "Listings", description = "Rental listings: public search, owner space, photos and favorites")
public class ListingController {

    private static final String IS_PUBLISHER = "hasAnyRole('OWNER', 'SEMSAR')";

    private final ListingService listingService;

    public ListingController(ListingService listingService) {
        this.listingService = listingService;
    }

    @GetMapping
    @Operation(summary = "Search published listings (public)")
    public PageResponse<ListingResponse> search(
            @Valid @ParameterObject @ModelAttribute ListingSearchRequest search,
            @AuthenticationPrincipal Jwt jwt) {
        return listingService.search(search, jwt);
    }

    @GetMapping("/{id}")
    @Operation(summary = "Read a published listing (public), or one's own draft or archive")
    public ListingResponse get(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        return listingService.get(id, jwt);
    }

    @GetMapping("/{id}/images/{imageId}")
    @Operation(summary = "Download a photo; same visibility as its listing")
    public ResponseEntity<Resource> getImage(
            @PathVariable UUID id, @PathVariable UUID imageId, @AuthenticationPrincipal Jwt jwt) {
        ListingService.ListingPhoto photo = listingService.getImage(id, imageId, jwt);
        CacheControl cache = photo.publiclyVisible()
                ? CacheControl.maxAge(Duration.ofHours(1)).cachePublic()
                : CacheControl.noStore();
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(photo.contentType()))
                .cacheControl(cache)
                .body(photo.resource());
    }

    @GetMapping("/mine")
    @PreAuthorize(IS_PUBLISHER)
    @Operation(summary = "List one's own listings, whatever their status")
    public PageResponse<ListingResponse> listMine(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size) {
        return listingService.listMine(jwt, page, size);
    }

    @PostMapping
    @PreAuthorize(IS_PUBLISHER)
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Create a draft listing")
    public ListingResponse create(@Valid @RequestBody ListingRequest request, @AuthenticationPrincipal Jwt jwt) {
        return listingService.create(request, jwt);
    }

    @PutMapping("/{id}")
    @PreAuthorize(IS_PUBLISHER)
    @Operation(summary = "Update one's own listing")
    public ListingResponse update(
            @PathVariable UUID id,
            @Valid @RequestBody ListingRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return listingService.update(id, request, jwt);
    }

    @PostMapping("/{id}/publish")
    @PreAuthorize(IS_PUBLISHER)
    @Operation(summary = "Publish one's own listing; at least one photo is required")
    public ListingResponse publish(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        return listingService.publish(id, jwt);
    }

    @PostMapping("/{id}/archive")
    @PreAuthorize(IS_PUBLISHER)
    @Operation(summary = "Archive one's own listing; it can be published again later")
    public ListingResponse archive(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        return listingService.archive(id, jwt);
    }

    @PostMapping(path = "/{id}/images", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize(IS_PUBLISHER)
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Add a JPEG or PNG photo (5 MB maximum, 8 photos per listing)")
    public ListingResponse addImage(
            @PathVariable UUID id,
            @RequestPart("file") MultipartFile file,
            @AuthenticationPrincipal Jwt jwt) throws IOException {
        return listingService.addImage(id, file.getBytes(), jwt);
    }

    @DeleteMapping("/{id}/images/{imageId}")
    @PreAuthorize(IS_PUBLISHER)
    @Operation(summary = "Remove a photo from one's own listing")
    public ListingResponse removeImage(
            @PathVariable UUID id, @PathVariable UUID imageId, @AuthenticationPrincipal Jwt jwt) {
        return listingService.removeImage(id, imageId, jwt);
    }

    @GetMapping("/favorites")
    @Operation(summary = "List one's own favorites that are still published")
    public PageResponse<ListingResponse> listFavorites(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = "0") @Min(0) int page,
            @RequestParam(defaultValue = "20") @Min(1) @Max(50) int size) {
        return listingService.listFavorites(jwt, page, size);
    }

    @PutMapping("/{id}/favorite")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Add a listing to one's own favorites (idempotent)")
    public void addFavorite(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        listingService.addFavorite(id, jwt);
    }

    @DeleteMapping("/{id}/favorite")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Remove a listing from one's own favorites (idempotent)")
    public void removeFavorite(@PathVariable UUID id, @AuthenticationPrincipal Jwt jwt) {
        listingService.removeFavorite(id, jwt);
    }
}
