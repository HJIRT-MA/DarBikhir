package com.darbikhir.community.entity;

import com.darbikhir.user.entity.User;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import org.hibernate.annotations.DynamicUpdate;

import java.time.Instant;
import java.util.UUID;

/** Only changed columns are written, so an edit cannot undo a simultaneous vote or moderation decision. */
@Entity
@DynamicUpdate
@Table(name = "comments")
public class Comment extends Contribution {

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "post_id", nullable = false, updatable = false)
    private Post post;

    /** Null for a comment on the post itself. */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "parent_id", updatable = false)
    private Comment parent;

    /** The comment that starts the thread; null for that comment itself. */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "root_id", updatable = false)
    private Comment root;

    /** 0 for a comment on the post, 1 for its replies, and so on. */
    @Column(name = "depth", nullable = false, updatable = false)
    private int depth;

    @Column(name = "body", nullable = false, length = 2000)
    private String body;

    /** Set when the author deletes a comment that has replies: the text is erased and the replies stay. */
    @Column(name = "deleted_at")
    private Instant deletedAt;

    protected Comment() {
    }

    public Comment(Post post, Comment parent, User author, String body) {
        super(author);
        this.post = post;
        this.parent = parent;
        if (parent != null) {
            this.root = parent.root == null ? parent : parent.root;
            this.depth = parent.depth + 1;
        }
        this.body = body;
    }

    public void edit(String newBody) {
        this.body = newBody;
        markEdited();
    }

    public void erase() {
        this.body = "";
        this.deletedAt = Instant.now();
    }

    @Override
    public boolean isVisibleToEveryone() {
        return deletedAt == null && super.isVisibleToEveryone();
    }

    @Override
    public boolean isVisibleTo(UUID viewerId) {
        return deletedAt == null && super.isVisibleTo(viewerId);
    }

    public boolean isErased() {
        return deletedAt != null;
    }

    public int getDepth() {
        return depth;
    }

    public Comment getRoot() {
        return root;
    }

    public Post getPost() {
        return post;
    }

    public Comment getParent() {
        return parent;
    }

    public String getBody() {
        return body;
    }
}
