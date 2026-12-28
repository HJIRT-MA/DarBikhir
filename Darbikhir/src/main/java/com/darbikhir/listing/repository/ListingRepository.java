package com.darbikhir.listing.repository;

import com.darbikhir.listing.entity.Listing;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

public interface ListingRepository extends JpaRepository<Listing, UUID>, JpaSpecificationExecutor<Listing> {

    @Override
    @EntityGraph(attributePaths = "owner")
    Page<Listing> findAll(Specification<Listing> spec, Pageable pageable);

    @EntityGraph(attributePaths = "owner")
    Optional<Listing> findWithOwnerById(UUID id);

    @EntityGraph(attributePaths = "owner")
    Page<Listing> findByOwnerIdOrderByUpdatedAtDescIdAsc(UUID ownerId, Pageable pageable);

    @Query("""
            select l from ListingFavorite f join f.listing l join fetch l.owner o
            where f.userId = :userId
              and l.status = com.darbikhir.listing.entity.ListingStatus.PUBLISHED
              and l.hiddenAt is null
              and o.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            order by f.createdAt desc, l.id
            """)
    Page<Listing> findVisibleFavorites(@Param("userId") UUID userId, Pageable pageable);

    @Query("select l from Listing l join fetch l.owner where l.hiddenAt is not null order by l.hiddenAt desc, l.id")
    Page<Listing> findHidden(Pageable pageable);

    @Query("""
            select count(l.id) from Listing l where l.owner.id = :ownerId and l.hiddenAt is null
              and l.status = com.darbikhir.listing.entity.ListingStatus.PUBLISHED
            """)
    long countVisibleByOwner(@Param("ownerId") UUID ownerId);

    @Query("select f.listingId from ListingFavorite f where f.userId = :userId and f.listingId in :listingIds")
    Set<UUID> findFavoriteIds(@Param("userId") UUID userId, @Param("listingIds") Collection<UUID> listingIds);

    record Unplaced(UUID id, String city, String district) {
    }

    @Query("""
            select new com.darbikhir.listing.repository.ListingRepository$Unplaced(l.id, l.city, l.district)
            from Listing l where l.zoneKey is null
            """)
    List<Unplaced> findUnplaced();

    /** Does not count as an edit: the last change of the owner keeps its date. */
    @Modifying
    @Query("""
            update Listing l set l.zoneKey = :zoneKey, l.latitude = :latitude, l.longitude = :longitude
            where l.id = :id and l.zoneKey is null
            """)
    int place(@Param("id") UUID id, @Param("zoneKey") String zoneKey,
              @Param("latitude") double latitude, @Param("longitude") double longitude);

    /** @param minMonthlyPrice null when the zone only has rentals priced per night */
    record ZoneCount(String zoneKey, long listings, BigDecimal minMonthlyPrice) {
    }

    @Query("""
            select new com.darbikhir.listing.repository.ListingRepository$ZoneCount(l.zoneKey, count(l.id),
                min(case when l.rentalType <> com.darbikhir.listing.entity.RentalType.SHORT_TERM then l.price end))
            from Listing l
            where l.zoneKey is not null and l.hiddenAt is null
              and l.status = com.darbikhir.listing.entity.ListingStatus.PUBLISHED
              and l.owner.status = com.darbikhir.user.entity.UserStatus.ACTIVE
            group by l.zoneKey
            """)
    List<ZoneCount> countVisibleByZone();

    @Modifying
    @Query(nativeQuery = true, value = """
            INSERT INTO listing_favorites (user_id, listing_id, created_at) VALUES (:userId, :listingId, :now)
            ON CONFLICT DO NOTHING
            """)
    void addFavorite(@Param("userId") UUID userId, @Param("listingId") UUID listingId, @Param("now") Instant now);

    @Modifying
    @Query(nativeQuery = true,
            value = "DELETE FROM listing_favorites WHERE user_id = :userId AND listing_id = :listingId")
    void removeFavorite(@Param("userId") UUID userId, @Param("listingId") UUID listingId);
}
