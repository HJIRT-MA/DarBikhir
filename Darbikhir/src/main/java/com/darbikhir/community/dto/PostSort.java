package com.darbikhir.community.dto;

import org.springframework.data.domain.Sort;

public enum PostSort {
    HOT(Sort.by(Sort.Direction.DESC, "hot")),
    NEWEST(Sort.by(Sort.Direction.DESC, "createdAt")),
    TOP(Sort.by(Sort.Direction.DESC, "score", "createdAt"));

    private final Sort sort;

    PostSort(Sort sort) {
        // The id breaks ties, otherwise equal scores could repeat or vanish between two pages.
        this.sort = sort.and(Sort.by("id"));
    }

    public Sort toSort() {
        return sort;
    }
}
