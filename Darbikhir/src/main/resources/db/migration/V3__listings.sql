CREATE TABLE listings (
    id UUID PRIMARY KEY,
    owner_id UUID NOT NULL,
    title VARCHAR(180) NOT NULL,
    description TEXT NOT NULL,
    city VARCHAR(100) NOT NULL,
    city_key VARCHAR(100) NOT NULL,
    district VARCHAR(120) NOT NULL,
    address VARCHAR(255),
    search_text VARCHAR(500) NOT NULL,
    price NUMERIC(12, 2) NOT NULL,
    property_type VARCHAR(24) NOT NULL,
    rental_type VARCHAR(24) NOT NULL,
    bedrooms INTEGER NOT NULL,
    bathrooms INTEGER NOT NULL,
    area INTEGER NOT NULL,
    furnished BOOLEAN NOT NULL,
    available_from DATE,
    status VARCHAR(24) NOT NULL,
    published_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_listings_owner FOREIGN KEY (owner_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_listings_price CHECK (price > 0),
    CONSTRAINT chk_listings_status CHECK (status IN ('DRAFT', 'PUBLISHED', 'ARCHIVED')),
    CONSTRAINT chk_listings_published_at CHECK (status <> 'PUBLISHED' OR published_at IS NOT NULL)
);

CREATE INDEX idx_listings_status_published_at ON listings (status, published_at);
CREATE INDEX idx_listings_status_city_price ON listings (status, city_key, price);
CREATE INDEX idx_listings_owner ON listings (owner_id);

CREATE TABLE listing_features (
    listing_id UUID NOT NULL,
    feature VARCHAR(32) NOT NULL,
    PRIMARY KEY (listing_id, feature),
    CONSTRAINT fk_listing_features_listing FOREIGN KEY (listing_id) REFERENCES listings (id) ON DELETE CASCADE
);

CREATE TABLE listing_images (
    id UUID PRIMARY KEY,
    listing_id UUID NOT NULL,
    storage_key VARCHAR(255) NOT NULL UNIQUE,
    content_type VARCHAR(80) NOT NULL,
    size_bytes BIGINT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_listing_images_listing FOREIGN KEY (listing_id) REFERENCES listings (id) ON DELETE CASCADE
);

CREATE INDEX idx_listing_images_listing ON listing_images (listing_id, created_at);

CREATE TABLE listing_favorites (
    user_id UUID NOT NULL,
    listing_id UUID NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (user_id, listing_id),
    CONSTRAINT fk_listing_favorites_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_listing_favorites_listing FOREIGN KEY (listing_id) REFERENCES listings (id) ON DELETE CASCADE
);

CREATE INDEX idx_listing_favorites_listing ON listing_favorites (listing_id);
