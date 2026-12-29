ALTER TABLE posts ADD COLUMN tag VARCHAR(16);
ALTER TABLE posts ADD CONSTRAINT chk_posts_tag
    CHECK (tag IS NULL OR tag IN ('QUESTION', 'ADVICE', 'REVIEW', 'LOOKING_FOR', 'WARNING'));
ALTER TABLE posts ADD COLUMN link_url VARCHAR(500);
ALTER TABLE posts ADD COLUMN listing_id UUID;
ALTER TABLE posts ADD CONSTRAINT fk_posts_listing FOREIGN KEY (listing_id) REFERENCES listings (id) ON DELETE SET NULL;
CREATE INDEX idx_posts_listing ON posts (listing_id);

-- Set by the moderators of the community.
ALTER TABLE posts ADD COLUMN pinned BOOLEAN DEFAULT FALSE NOT NULL;
ALTER TABLE posts ADD COLUMN locked BOOLEAN DEFAULT FALSE NOT NULL;

-- True when the moderators of the community hid the content: they can show it again.
-- What an administrator hid can only be restored by an administrator.
ALTER TABLE posts ADD COLUMN hidden_by_community BOOLEAN DEFAULT FALSE NOT NULL;
ALTER TABLE posts ADD CONSTRAINT chk_posts_hidden_by_community
    CHECK (hidden_by_community = FALSE OR hidden_at IS NOT NULL);
ALTER TABLE comments ADD COLUMN hidden_by_community BOOLEAN DEFAULT FALSE NOT NULL;
ALTER TABLE comments ADD CONSTRAINT chk_comments_hidden_by_community
    CHECK (hidden_by_community = FALSE OR hidden_at IS NOT NULL);

-- Rank of the "hot" order, the same formula as HotRank.java: votes help, and time slowly wins.
ALTER TABLE posts ADD COLUMN hot DOUBLE PRECISION DEFAULT 0 NOT NULL;
UPDATE posts SET hot = SIGN(score) * LOG10(CAST(GREATEST(ABS(score), 1) AS DOUBLE PRECISION))
    + CAST(EXTRACT(EPOCH FROM created_at) AS DOUBLE PRECISION) / 45000;
CREATE INDEX idx_posts_hot ON posts (hot);
CREATE INDEX idx_posts_community_hot ON posts (community_slug, hot);
CREATE INDEX idx_posts_created_at ON posts (created_at);

-- Title and text in lower case and without accents, for the search. The application writes it from now on.
ALTER TABLE posts ADD COLUMN search_text TEXT;
UPDATE posts SET search_text = TRANSLATE(LOWER(title || ' ' || body),
    'àâäáãèéêëìíîïòóôöõùúûüçñ''’-', 'aaaaaeeeeiiiiooooouuuucn   ');
ALTER TABLE posts ALTER COLUMN search_text SET NOT NULL;

CREATE TABLE post_images (
    id UUID PRIMARY KEY,
    post_id UUID NOT NULL,
    storage_key VARCHAR(255) NOT NULL UNIQUE,
    content_type VARCHAR(80) NOT NULL,
    size_bytes BIGINT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_post_images_post FOREIGN KEY (post_id) REFERENCES posts (id) ON DELETE CASCADE
);

CREATE INDEX idx_post_images_post ON post_images (post_id, created_at);

CREATE TABLE saved_posts (
    user_id UUID NOT NULL,
    post_id UUID NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (user_id, post_id),
    CONSTRAINT fk_saved_posts_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_saved_posts_post FOREIGN KEY (post_id) REFERENCES posts (id) ON DELETE CASCADE
);

CREATE INDEX idx_saved_posts_post ON saved_posts (post_id);
