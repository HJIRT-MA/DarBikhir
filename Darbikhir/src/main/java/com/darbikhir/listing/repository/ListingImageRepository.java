package com.darbikhir.listing.repository;

import com.darbikhir.listing.entity.ListingImage;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ListingImageRepository extends JpaRepository<ListingImage, UUID> {

    List<ListingImage> findByListingIdOrderByCreatedAtAsc(UUID listingId);

    Optional<ListingImage> findByIdAndListingId(UUID id, UUID listingId);
}
