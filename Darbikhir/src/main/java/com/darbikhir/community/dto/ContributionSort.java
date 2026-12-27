package com.darbikhir.community.dto;

import org.springframework.data.domain.Sort;

public enum ContributionSort {
    NEWEST(Sort.by(Sort.Direction.DESC, "createdAt")),
    TOP(Sort.by(Sort.Direction.DESC, "score", "createdAt"));

    private final Sort sort;

    ContributionSort(Sort sort) {
        // The id breaks ties, otherwise equal scores could repeat or vanish between two pages.
        this.sort = sort.and(Sort.by("id"));
    }

    public Sort toSort() {
        return sort;
    }
}
