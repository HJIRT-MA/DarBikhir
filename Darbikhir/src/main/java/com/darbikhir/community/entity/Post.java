package com.darbikhir.community.entity;

import com.darbikhir.common.text.SearchText;
import com.darbikhir.listing.entity.Listing;
import com.darbikhir.user.entity.User;
import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToMany;
import jakarta.persistence.OrderBy;
import jakarta.persistence.Table;
import org.hibernate.annotations.DynamicUpdate;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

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

    @Enumerated(EnumType.STRING)
    @Column(name = "tag", length = 16)
    private PostTag tag;

    @Column(name = "link_url", length = 500)
    private String linkUrl;

    /** A listing shown under the post; null when there is none or when its owner deleted it. */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "listing_id")
    private Listing listing;

    @OneToMany(mappedBy = "post", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("createdAt ASC, id ASC")
    private List<PostImage> images = new ArrayList<>();

    /** Normalized title and text, used by the search. */
    @Column(name = "search_text", nullable = false, columnDefinition = "TEXT")
    private String searchText;

    /** See HotRank. */
    @Column(name = "hot", nullable = false)
    private double hot;

    /** Shown first in its community. */
    @Column(name = "pinned", nullable = false)
    private boolean pinned;

    /** Nobody can comment any more. */
    @Column(name = "locked", nullable = false)
    private boolean locked;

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
        write(title, body);
        this.hot = HotRank.of(0, getCreatedAt());
    }

    private void write(String newTitle, String newBody) {
        this.title = newTitle;
        this.body = newBody;
        this.searchText = SearchText.normalize(newTitle + " " + newBody);
    }

    public void attach(PostTag newTag, String newLinkUrl, Listing newListing) {
        this.tag = newTag;
        this.linkUrl = newLinkUrl;
        this.listing = newListing;
    }

    public void addImage(String storageKey, String contentType, long sizeBytes) {
        images.add(new PostImage(this, storageKey, contentType, sizeBytes));
    }

    public void removeImage(PostImage image) {
        images.remove(image);
    }

    @Override
    public void setScore(int score) {
        super.setScore(score);
        this.hot = HotRank.of(score, getCreatedAt());
    }

    public void edit(String newTitle, String newBody) {
        write(newTitle, newBody);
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

    @Override
    public void hideByCommunity(String reason) {
        super.hideByCommunity(reason);
        this.pinned = false;
    }

    public void setPinned(boolean pinned) {
        this.pinned = pinned;
    }

    public void setLocked(boolean locked) {
        this.locked = locked;
    }

    public boolean isPinned() {
        return pinned;
    }

    public boolean isLocked() {
        return locked;
    }

    public PostTag getTag() {
        return tag;
    }

    public String getLinkUrl() {
        return linkUrl;
    }

    public Listing getListing() {
        return listing;
    }

    public List<PostImage> getImages() {
        return Collections.unmodifiableList(images);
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
