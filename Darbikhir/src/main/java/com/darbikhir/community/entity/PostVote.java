package com.darbikhir.community.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.util.UUID;

/** The primary key allows one vote per member and post. */
@Entity
@Table(name = "post_votes")
@IdClass(PostVote.Key.class)
public class PostVote {

    @Id
    @Column(name = "user_id")
    private UUID userId;

    @Id
    @Column(name = "post_id")
    private UUID postId;

    /** 1 for, -1 against. */
    @Column(name = "direction", nullable = false)
    private int direction;

    protected PostVote() {
    }

    public PostVote(UUID userId, UUID postId, int direction) {
        this.userId = userId;
        this.postId = postId;
        this.direction = direction;
    }

    public UUID getPostId() {
        return postId;
    }

    public int getDirection() {
        return direction;
    }

    public record Key(UUID userId, UUID postId) implements Serializable {
    }
}
