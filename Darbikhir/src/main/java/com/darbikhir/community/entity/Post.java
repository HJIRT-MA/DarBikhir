package com.darbikhir.community.entity;

import com.darbikhir.user.entity.User;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import org.hibernate.annotations.DynamicUpdate;

/** Only changed columns are written, so an edit cannot undo a simultaneous vote or moderation decision. */
@Entity
@DynamicUpdate
@Table(name = "posts")
public class Post extends Contribution {

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "community_slug", nullable = false, updatable = false)
    private Community community;

    @Column(name = "title", nullable = false, length = 180)
    private String title;

    @Column(name = "body", nullable = false, columnDefinition = "TEXT")
    private String body;

    /** Hidden because of its number of reports; an administrator has not decided yet. */
    @Column(name = "hidden_automatically", nullable = false)
    private boolean hiddenAutomatically;

    protected Post() {
    }

    public Post(Community community, User author, String title, String body) {
        super(author);
        this.community = community;
        this.title = title;
        this.body = body;
    }

    public void edit(String newTitle, String newBody) {
        this.title = newTitle;
        this.body = newBody;
        markEdited();
    }

    public void hideAutomatically(String reason) {
        if (!isHidden()) {
            super.hide(reason);
            this.hiddenAutomatically = true;
        }
    }

    /** The decision of a moderator replaces an automatic one. */
    @Override
    public void hide(String reason) {
        if (hiddenAutomatically) {
            restore();
        }
        super.hide(reason);
    }

    @Override
    public void restore() {
        super.restore();
        this.hiddenAutomatically = false;
    }

    public boolean isHiddenAutomatically() {
        return hiddenAutomatically;
    }

    public Community getCommunity() {
        return community;
    }

    public String getTitle() {
        return title;
    }

    public String getBody() {
        return body;
    }
}
