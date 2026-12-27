package com.darbikhir.community.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.util.UUID;

/** The primary key allows one vote per member and comment. */
@Entity
@Table(name = "comment_votes")
@IdClass(CommentVote.Key.class)
public class CommentVote {

    @Id
    @Column(name = "user_id")
    private UUID userId;

    @Id
    @Column(name = "comment_id")
    private UUID commentId;

    /** 1 for, -1 against. */
    @Column(name = "direction", nullable = false)
    private int direction;

    protected CommentVote() {
    }

    public CommentVote(UUID userId, UUID commentId, int direction) {
        this.userId = userId;
        this.commentId = commentId;
        this.direction = direction;
    }

    public UUID getCommentId() {
        return commentId;
    }

    public int getDirection() {
        return direction;
    }

    public record Key(UUID userId, UUID commentId) implements Serializable {
    }
}
