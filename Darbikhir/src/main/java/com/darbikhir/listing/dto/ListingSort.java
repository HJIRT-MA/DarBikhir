package com.darbikhir.listing.dto;

import org.springframework.data.domain.Sort;

public enum ListingSort {
    NEWEST(Sort.by(Sort.Direction.DESC, "publishedAt")),
    PRICE_ASC(Sort.by(Sort.Direction.ASC, "price")),
    PRICE_DESC(Sort.by(Sort.Direction.DESC, "price"));

    private final Sort sort;

    ListingSort(Sort sort) {
        // The id breaks ties, otherwise equal prices could repeat or vanish between two pages.
        this.sort = sort.and(Sort.by("id"));
    }

    public Sort toSort() {
        return sort;
    }
}
