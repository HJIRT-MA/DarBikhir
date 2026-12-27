-- True while a post is hidden because of its number of reports, until an administrator decides.
ALTER TABLE posts ADD COLUMN hidden_automatically BOOLEAN DEFAULT FALSE NOT NULL;
ALTER TABLE posts ADD CONSTRAINT chk_posts_hidden_automatically
    CHECK (hidden_automatically = FALSE OR hidden_at IS NOT NULL);
