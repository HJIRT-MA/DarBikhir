package com.darbikhir.community.dto;

import com.darbikhir.community.entity.PostImage;

import java.util.UUID;

public record PostImageResponse(UUID id, String url) {

    public static PostImageResponse from(UUID postId, PostImage image) {
        return new PostImageResponse(image.getId(), "/api/v1/posts/" + postId + "/images/" + image.getId());
    }
}
