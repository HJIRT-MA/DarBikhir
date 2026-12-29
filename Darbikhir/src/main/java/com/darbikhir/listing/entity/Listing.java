package com.darbikhir.listing.entity;

import com.darbikhir.common.geo.GeoPoint;
import com.darbikhir.common.text.SearchText;
import com.darbikhir.user.entity.User;
import com.darbikhir.user.entity.UserStatus;
import jakarta.persistence.CascadeType;
import jakarta.persistence.CollectionTable;
import jakarta.persistence.Column;
import jakarta.persistence.ElementCollection;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToMany;
import jakarta.persistence.OrderBy;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import org.hibernate.annotations.DynamicUpdate;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/** Only changed columns are written, so an edit cannot undo a simultaneous moderation decision. */
@Entity
@DynamicUpdate
@Table(name = "listings")
public class Listing {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "owner_id", nullable = false, updatable = false)
    private User owner;

    @Column(name = "title", nullable = false, length = 180)
    private String title;

    @Column(name = "description", nullable = false, columnDefinition = "TEXT")
    private String description;

    @Column(name = "city", nullable = false, length = 100)
    private String city;

    /** Normalized city, so that "Fès" and "fes" match. */
    @Column(name = "city_key", nullable = false, length = 100)
    private String cityKey;

    @Column(name = "district", nullable = false, length = 120)
    private String district;

    /** Exact address, only ever returned to the owner of the listing. */
    @Column(name = "address", length = 255)
    private String address;

    /** Approximate position: the place chosen by the owner, or guessed from the city for the older listings. */
    @Column(name = "latitude")
    private Double latitude;

    @Column(name = "longitude")
    private Double longitude;

    /** Key of the Place of the listing, or only its normalized city when the directory does not know it. */
    @Column(name = "zone_key", length = 160)
    private String zoneKey;

    @Column(name = "place_chosen", nullable = false)
    private boolean placeChosen;

    /** Normalized title, city and district, used by the free text search. */
    @Column(name = "search_text", nullable = false, length = 500)
    private String searchText;

    /** In MAD: per month, or per night for short-term rentals. */
    @Column(name = "price", nullable = false, precision = 12, scale = 2)
    private BigDecimal price;

    @Enumerated(EnumType.STRING)
    @Column(name = "property_type", nullable = false, length = 24)
    private PropertyType propertyType;

    @Enumerated(EnumType.STRING)
    @Column(name = "rental_type", nullable = false, length = 24)
    private RentalType rentalType;

    @Column(name = "bedrooms", nullable = false)
    private int bedrooms;

    @Column(name = "bathrooms", nullable = false)
    private int bathrooms;

    /** In square meters. */
    @Column(name = "area", nullable = false)
    private int area;

    @Column(name = "furnished", nullable = false)
    private boolean furnished;

    /** Null when the property is available immediately. */
    @Column(name = "available_from")
    private LocalDate availableFrom;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 24)
    private ListingStatus status = ListingStatus.DRAFT;

    @ElementCollection(fetch = FetchType.LAZY)
    @CollectionTable(name = "listing_features", joinColumns = @JoinColumn(name = "listing_id"))
    @Column(name = "feature", nullable = false, length = 32)
    @Enumerated(EnumType.STRING)
    private Set<ListingFeature> features = new HashSet<>();

    /** The first image is the cover. */
    @OneToMany(mappedBy = "listing", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("createdAt ASC, id ASC")
    private List<ListingImage> images = new ArrayList<>();

    @Column(name = "published_at")
    private Instant publishedAt;

    /** Set by a moderator, whatever the status chosen by the owner. */
    @Column(name = "hidden_at")
    private Instant hiddenAt;

    /** Written by the moderator and shown to the owner. */
    @Column(name = "hidden_reason", length = 500)
    private String hiddenReason;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected Listing() {
    }

    public Listing(User owner) {
        this.owner = owner;
    }

    @PrePersist
    protected void onCreate() {
        Instant now = Instant.now();
        this.createdAt = now;
        this.updatedAt = now;
        refreshSearchColumns();
    }

    @PreUpdate
    protected void onUpdate() {
        this.updatedAt = Instant.now();
        refreshSearchColumns();
    }

    private void refreshSearchColumns() {
        this.cityKey = SearchText.normalize(city);
        this.searchText = SearchText.normalize(title + " " + city + " " + district);
    }

    /** The place that the owner chose on the map. */
    public void placeAt(String zoneKey, GeoPoint position) {
        this.zoneKey = zoneKey;
        this.latitude = position.latitude();
        this.longitude = position.longitude();
        this.placeChosen = true;
    }

    public boolean isPlaceChosen() {
        return placeChosen;
    }

    /** Null when the listing is not on the map. */
    public GeoPoint getPosition() {
        return zoneKey == null ? null : new GeoPoint(latitude, longitude);
    }

    public String getZoneKey() {
        return zoneKey;
    }

    public void publish() {
        this.status = ListingStatus.PUBLISHED;
        this.publishedAt = Instant.now();
    }

    public void archive() {
        this.status = ListingStatus.ARCHIVED;
    }

    public boolean isPublished() {
        return status == ListingStatus.PUBLISHED;
    }

    public void hide(String reason) {
        if (hiddenAt == null) {
            this.hiddenAt = Instant.now();
            this.hiddenReason = reason;
        }
    }

    public void restore() {
        this.hiddenAt = null;
        this.hiddenReason = null;
    }

    public boolean isHidden() {
        return hiddenAt != null;
    }

    public boolean isOwnedBy(UUID userId) {
        return owner.getId().equals(userId);
    }

    public boolean isVisibleToEveryone() {
        return isPublished() && !isHidden() && owner.getStatus() == UserStatus.ACTIVE;
    }

    /** Owners also see their own drafts, archives and hidden listings. */
    public boolean isVisibleTo(UUID viewerId) {
        return isVisibleToEveryone() || isOwnedBy(viewerId);
    }

    public void replaceFeatures(Collection<ListingFeature> newFeatures) {
        features.retainAll(newFeatures);
        features.addAll(newFeatures);
    }

    public ListingImage addImage(String storageKey, String contentType, long sizeBytes) {
        ListingImage image = new ListingImage(this, storageKey, contentType, sizeBytes);
        images.add(image);
        return image;
    }

    public void removeImage(ListingImage image) {
        images.remove(image);
    }

    public UUID getId() {
        return id;
    }

    public User getOwner() {
        return owner;
    }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }

    public String getCity() {
        return city;
    }

    public void setCity(String city) {
        this.city = city;
    }

    public String getDistrict() {
        return district;
    }

    public void setDistrict(String district) {
        this.district = district;
    }

    public String getAddress() {
        return address;
    }

    public void setAddress(String address) {
        this.address = address;
    }

    public BigDecimal getPrice() {
        return price;
    }

    public void setPrice(BigDecimal price) {
        this.price = price;
    }

    public PropertyType getPropertyType() {
        return propertyType;
    }

    public void setPropertyType(PropertyType propertyType) {
        this.propertyType = propertyType;
    }

    public RentalType getRentalType() {
        return rentalType;
    }

    public void setRentalType(RentalType rentalType) {
        this.rentalType = rentalType;
    }

    public int getBedrooms() {
        return bedrooms;
    }

    public void setBedrooms(int bedrooms) {
        this.bedrooms = bedrooms;
    }

    public int getBathrooms() {
        return bathrooms;
    }

    public void setBathrooms(int bathrooms) {
        this.bathrooms = bathrooms;
    }

    public int getArea() {
        return area;
    }

    public void setArea(int area) {
        this.area = area;
    }

    public boolean isFurnished() {
        return furnished;
    }

    public void setFurnished(boolean furnished) {
        this.furnished = furnished;
    }

    public LocalDate getAvailableFrom() {
        return availableFrom;
    }

    public void setAvailableFrom(LocalDate availableFrom) {
        this.availableFrom = availableFrom;
    }

    public ListingStatus getStatus() {
        return status;
    }

    public Set<ListingFeature> getFeatures() {
        return Set.copyOf(features);
    }

    public List<ListingImage> getImages() {
        return List.copyOf(images);
    }

    public Instant getHiddenAt() {
        return hiddenAt;
    }

    public String getHiddenReason() {
        return hiddenReason;
    }

    public Instant getPublishedAt() {
        return publishedAt;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
