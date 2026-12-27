package com.darbikhir.listing.dto;

import com.darbikhir.listing.entity.ListingImage;

import java.util.UUID;

public record ListingImageResponse(UUID id, String url) {

    public static ListingImageResponse from(ListingImage image) {
        return new ListingImageResponse(
                image.getId(),
                "/api/v1/listings/" + image.getListing().getId() + "/images/" + image.getId());
    }
}
