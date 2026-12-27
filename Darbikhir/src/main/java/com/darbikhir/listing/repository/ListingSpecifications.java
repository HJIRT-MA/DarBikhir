package com.darbikhir.listing.repository;

import com.darbikhir.common.text.SearchText;
import com.darbikhir.listing.dto.ListingSearchRequest;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.listing.entity.ListingFeature;
import com.darbikhir.listing.entity.ListingStatus;
import com.darbikhir.user.entity.UserStatus;
import jakarta.persistence.criteria.Expression;
import jakarta.persistence.criteria.Predicate;
import org.springframework.data.jpa.domain.Specification;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;

public final class ListingSpecifications {

    private static final char ESCAPE = '\\';

    private ListingSpecifications() {
    }

    /** Published listings that are not hidden and whose owner is not suspended, narrowed by the criteria that are present. */
    public static Specification<Listing> visibleMatching(ListingSearchRequest search) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            predicates.add(cb.equal(root.get("status"), ListingStatus.PUBLISHED));
            predicates.add(cb.isNull(root.get("hiddenAt")));
            predicates.add(cb.equal(root.get("owner").get("status"), UserStatus.ACTIVE));

            for (String word : SearchText.normalize(search.q()).split(" ")) {
                if (!word.isEmpty()) {
                    predicates.add(cb.like(root.get("searchText"), "%" + escapeLike(word) + "%", ESCAPE));
                }
            }
            String city = SearchText.normalize(search.city());
            if (!city.isEmpty()) {
                predicates.add(cb.equal(root.get("cityKey"), city));
            }
            if (search.minPrice() != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("price"), search.minPrice()));
            }
            if (search.maxPrice() != null) {
                predicates.add(cb.lessThanOrEqualTo(root.get("price"), search.maxPrice()));
            }
            if (search.propertyType() != null) {
                predicates.add(cb.equal(root.get("propertyType"), search.propertyType()));
            }
            if (search.rentalType() != null) {
                predicates.add(cb.equal(root.get("rentalType"), search.rentalType()));
            }
            if (search.minBedrooms() != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("bedrooms"), search.minBedrooms()));
            }
            if (search.furnished() != null) {
                predicates.add(cb.equal(root.get("furnished"), search.furnished()));
            }
            if (search.availableOn() != null) {
                Expression<LocalDate> availableFrom = root.get("availableFrom");
                predicates.add(cb.or(
                        cb.isNull(availableFrom),
                        cb.lessThanOrEqualTo(availableFrom, search.availableOn())));
            }
            if (search.features() != null) {
                Expression<Set<ListingFeature>> features = root.get("features");
                search.features().forEach(feature -> predicates.add(cb.isMember(feature, features)));
            }
            return cb.and(predicates.toArray(Predicate[]::new));
        };
    }

    private static String escapeLike(String word) {
        return word.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_");
    }
}
