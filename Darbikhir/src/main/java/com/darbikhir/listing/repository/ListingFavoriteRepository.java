package com.darbikhir.listing.repository;

import com.darbikhir.listing.entity.ListingFavorite;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface ListingFavoriteRepository extends JpaRepository<ListingFavorite, UUID> {

    @EntityGraph(attributePaths = {"listing", "listing.owner"})
    Page<ListingFavorite> findByUserId(UUID userId, Pageable pageable);

    Optional<ListingFavorite> findByUserIdAndListingId(UUID userId, UUID listingId);

    boolean existsByUserIdAndListingId(UUID userId, UUID listingId);

    void deleteByUserIdAndListingId(UUID userId, UUID listingId);
}
