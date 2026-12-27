CREATE TABLE communities (
    slug VARCHAR(40) PRIMARY KEY,
    kind VARCHAR(16) NOT NULL,
    name VARCHAR(80) NOT NULL,
    description VARCHAR(255) NOT NULL,
    display_order INTEGER NOT NULL UNIQUE,
    CONSTRAINT chk_communities_kind CHECK (kind IN ('CITY', 'THEME'))
);

INSERT INTO communities (slug, kind, name, description, display_order) VALUES
    ('casablanca', 'CITY', 'Casablanca', 'Quartiers, loyers et bons plans à Casablanca.', 1),
    ('rabat', 'CITY', 'Rabat', 'Vivre et se loger à Rabat, Salé et Témara.', 2),
    ('marrakech', 'CITY', 'Marrakech', 'De la médina à Guéliz, tout sur la location à Marrakech.', 3),
    ('tanger', 'CITY', 'Tanger', 'Se loger à Tanger et dans sa région.', 4),
    ('fes', 'CITY', 'Fès', 'Questions et conseils pour se loger à Fès.', 5),
    ('agadir', 'CITY', 'Agadir', 'Location à l''année ou en saison à Agadir.', 6),
    ('colocation', 'THEME', 'Colocation', 'Trouver des colocataires et bien vivre ensemble.', 7),
    ('etudiants', 'THEME', 'Étudiants', 'Se loger près de son école avec un petit budget.', 8),
    ('droits-et-contrats', 'THEME', 'Droits et contrats', 'Bail, caution, préavis : partagez vos expériences.', 9),
    ('arnaques', 'THEME', 'Éviter les arnaques', 'Reconnaître les fausses annonces et prévenir les autres.', 10),
    ('demenagement-travaux', 'THEME', 'Déménagement et travaux', 'Artisans, déménageurs et petits travaux.', 11);

CREATE TABLE posts (
    id UUID PRIMARY KEY,
    community_slug VARCHAR(40) NOT NULL,
    author_id UUID NOT NULL,
    title VARCHAR(180) NOT NULL,
    body TEXT NOT NULL,
    score INTEGER NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    edited_at TIMESTAMP WITH TIME ZONE,
    hidden_at TIMESTAMP WITH TIME ZONE,
    hidden_reason VARCHAR(500),
    CONSTRAINT fk_posts_community FOREIGN KEY (community_slug) REFERENCES communities (slug),
    CONSTRAINT fk_posts_author FOREIGN KEY (author_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_posts_hidden CHECK (hidden_at IS NULL OR hidden_reason IS NOT NULL)
);

CREATE INDEX idx_posts_community_created_at ON posts (community_slug, created_at);
CREATE INDEX idx_posts_community_score ON posts (community_slug, score);
CREATE INDEX idx_posts_author ON posts (author_id);

-- parent_id is set for a reply. The service refuses a reply to a reply.
CREATE TABLE comments (
    id UUID PRIMARY KEY,
    post_id UUID NOT NULL,
    parent_id UUID,
    author_id UUID NOT NULL,
    body VARCHAR(2000) NOT NULL,
    score INTEGER NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    edited_at TIMESTAMP WITH TIME ZONE,
    deleted_at TIMESTAMP WITH TIME ZONE,
    hidden_at TIMESTAMP WITH TIME ZONE,
    hidden_reason VARCHAR(500),
    CONSTRAINT fk_comments_post FOREIGN KEY (post_id) REFERENCES posts (id) ON DELETE CASCADE,
    CONSTRAINT fk_comments_parent FOREIGN KEY (parent_id) REFERENCES comments (id) ON DELETE CASCADE,
    CONSTRAINT fk_comments_author FOREIGN KEY (author_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_comments_hidden CHECK (hidden_at IS NULL OR hidden_reason IS NOT NULL)
);

CREATE INDEX idx_comments_post ON comments (post_id, created_at);
CREATE INDEX idx_comments_parent ON comments (parent_id);
CREATE INDEX idx_comments_author ON comments (author_id);

-- The primary keys guarantee one vote per member and target.
CREATE TABLE post_votes (
    user_id UUID NOT NULL,
    post_id UUID NOT NULL,
    direction INTEGER NOT NULL,
    PRIMARY KEY (user_id, post_id),
    CONSTRAINT fk_post_votes_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_post_votes_post FOREIGN KEY (post_id) REFERENCES posts (id) ON DELETE CASCADE,
    CONSTRAINT chk_post_votes_direction CHECK (direction IN (-1, 1))
);

CREATE INDEX idx_post_votes_post ON post_votes (post_id);

CREATE TABLE comment_votes (
    user_id UUID NOT NULL,
    comment_id UUID NOT NULL,
    direction INTEGER NOT NULL,
    PRIMARY KEY (user_id, comment_id),
    CONSTRAINT fk_comment_votes_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_comment_votes_comment FOREIGN KEY (comment_id) REFERENCES comments (id) ON DELETE CASCADE,
    CONSTRAINT chk_comment_votes_direction CHECK (direction IN (-1, 1))
);

CREATE INDEX idx_comment_votes_comment ON comment_votes (comment_id);
