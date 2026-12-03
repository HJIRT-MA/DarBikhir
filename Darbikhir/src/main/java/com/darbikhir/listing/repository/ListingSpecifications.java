package com.darbikhir.listing.repository;

import com.darbikhir.listing.dto.ListingSearchFilter;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.entity.ListingStatus;
import jakarta.persistence.criteria.Predicate;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.util.StringUtils;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public final class ListingSpecifications {

    private ListingSpecifications() {
    }

    public static Specification<Listing> publishedWithFilter(ListingSearchFilter filter) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            predicates.add(cb.equal(root.get("status"), ListingStatus.PUBLISHED));

            if (filter == null) {
                return cb.and(predicates.toArray(Predicate[]::new));
            }
            if (StringUtils.hasText(filter.city())) {
                predicates.add(cb.equal(
                        cb.lower(root.get("city")),
                        filter.city().trim().toLowerCase(Locale.ROOT)));
            }
            if (StringUtils.hasText(filter.district())) {
                predicates.add(cb.like(
                        cb.lower(root.get("district")),
                        "%" + filter.district().trim().toLowerCase(Locale.ROOT) + "%"));
            }
            if (filter.minPrice() != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("price"), filter.minPrice()));
            }
            if (filter.maxPrice() != null) {
                predicates.add(cb.lessThanOrEqualTo(root.get("price"), filter.maxPrice()));
            }
            if (filter.propertyType() != null) {
                predicates.add(cb.equal(root.get("propertyType"), filter.propertyType()));
            }
            if (filter.rentalType() != null) {
                predicates.add(cb.equal(root.get("rentalType"), filter.rentalType()));
            }
            if (filter.bedrooms() != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("bedrooms"), filter.bedrooms()));
            }
            if (filter.furnished() != null) {
                predicates.add(cb.equal(root.get("furnished"), filter.furnished()));
            }
            if (filter.available() != null) {
                predicates.add(cb.equal(root.get("available"), filter.available()));
            }

            return cb.and(predicates.toArray(Predicate[]::new));
        };
    }
}
