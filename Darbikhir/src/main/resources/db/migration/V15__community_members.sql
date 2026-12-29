-- Members can now create communities. The ones of the project keep their order and have no creator.
ALTER TABLE communities DROP CONSTRAINT chk_communities_kind;
ALTER TABLE communities ADD CONSTRAINT chk_communities_kind CHECK (kind IN ('CITY', 'DISTRICT', 'THEME'));
ALTER TABLE communities ALTER COLUMN display_order DROP NOT NULL;

ALTER TABLE communities ADD COLUMN rules VARCHAR(2000) DEFAULT '' NOT NULL;
ALTER TABLE communities ADD COLUMN creator_id UUID;
ALTER TABLE communities ADD COLUMN created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP NOT NULL;
ALTER TABLE communities ADD CONSTRAINT fk_communities_creator
    FOREIGN KEY (creator_id) REFERENCES users (id) ON DELETE SET NULL;

-- Name without accents, spaces or punctuation: it refuses a second community with the same name.
ALTER TABLE communities ADD COLUMN name_key VARCHAR(80);
UPDATE communities SET name_key = REPLACE(slug, '-', '');
UPDATE communities SET name_key = 'eviterlesarnaques' WHERE slug = 'arnaques';
UPDATE communities SET name_key = 'demenagementettravaux' WHERE slug = 'demenagement-travaux';
ALTER TABLE communities ALTER COLUMN name_key SET NOT NULL;
ALTER TABLE communities ADD CONSTRAINT uk_communities_name_key UNIQUE (name_key);

INSERT INTO communities (slug, kind, name, name_key, description, display_order) VALUES
    ('meknes', 'CITY', 'Meknès', 'meknes', 'Se loger à Meknès et aux alentours.', 12),
    ('oujda', 'CITY', 'Oujda', 'oujda', 'Location et vie quotidienne à Oujda.', 13),
    ('kenitra', 'CITY', 'Kénitra', 'kenitra', 'Quartiers et loyers à Kénitra.', 14),
    ('tetouan', 'CITY', 'Tétouan', 'tetouan', 'Se loger à Tétouan et sur la côte.', 15),
    ('maarif-casablanca', 'DISTRICT', 'Maârif, Casablanca', 'maarifcasablanca',
        'Vivre et louer au Maârif.', 16),
    ('hay-hassani-casablanca', 'DISTRICT', 'Hay Hassani, Casablanca', 'hayhassanicasablanca',
        'Vivre et louer à Hay Hassani.', 17),
    ('agdal-rabat', 'DISTRICT', 'Agdal, Rabat', 'agdalrabat', 'Vivre et louer à l''Agdal.', 18),
    ('gueliz-marrakech', 'DISTRICT', 'Guéliz, Marrakech', 'guelizmarrakech', 'Vivre et louer à Guéliz.', 19);

UPDATE communities SET rules =
    'Restez respectueux.' || CHR(10)
    || 'N''indiquez ni adresse exacte, ni numéro de téléphone.' || CHR(10)
    || 'Pas de publicité, pas de fausse annonce.' || CHR(10)
    || 'Ne versez jamais d''argent avant d''avoir visité.';

CREATE TABLE community_members (
    community_slug VARCHAR(40) NOT NULL,
    user_id UUID NOT NULL,
    role VARCHAR(16) NOT NULL,
    joined_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (community_slug, user_id),
    CONSTRAINT fk_community_members_community FOREIGN KEY (community_slug) REFERENCES communities (slug) ON DELETE CASCADE,
    CONSTRAINT fk_community_members_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_community_members_role CHECK (role IN ('MEMBER', 'MODERATOR'))
);

CREATE INDEX idx_community_members_user ON community_members (user_id);

-- Those who already wrote in a community become its members.
INSERT INTO community_members (community_slug, user_id, role, joined_at)
SELECT p.community_slug, p.author_id, 'MEMBER', MIN(p.created_at) FROM posts p GROUP BY p.community_slug, p.author_id;

-- A banned member can still read the community, but no longer write or vote in it.
CREATE TABLE community_bans (
    community_slug VARCHAR(40) NOT NULL,
    user_id UUID NOT NULL,
    reason VARCHAR(500) NOT NULL,
    banned_by UUID,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (community_slug, user_id),
    CONSTRAINT fk_community_bans_community FOREIGN KEY (community_slug) REFERENCES communities (slug) ON DELETE CASCADE,
    CONSTRAINT fk_community_bans_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_community_bans_moderator FOREIGN KEY (banned_by) REFERENCES users (id) ON DELETE SET NULL
);

CREATE INDEX idx_community_bans_user ON community_bans (user_id);

-- The blocker no longer sees the posts and comments of the blocked member, who can no longer answer them.
CREATE TABLE user_blocks (
    blocker_id UUID NOT NULL,
    blocked_id UUID NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (blocker_id, blocked_id),
    CONSTRAINT fk_user_blocks_blocker FOREIGN KEY (blocker_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_user_blocks_blocked FOREIGN KEY (blocked_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_user_blocks_other CHECK (blocker_id <> blocked_id)
);

CREATE INDEX idx_user_blocks_blocked ON user_blocks (blocked_id);
