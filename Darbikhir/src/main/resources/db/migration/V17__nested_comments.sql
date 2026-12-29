-- Replies can now be answered. root_id is the comment that starts the thread, null for that comment itself:
-- one query reads a whole thread, whatever its depth. Until now, replies had one level only.
ALTER TABLE comments ADD COLUMN depth INTEGER DEFAULT 0 NOT NULL;
ALTER TABLE comments ADD COLUMN root_id UUID;
UPDATE comments SET depth = 1, root_id = parent_id WHERE parent_id IS NOT NULL;
ALTER TABLE comments ADD CONSTRAINT fk_comments_root FOREIGN KEY (root_id) REFERENCES comments (id) ON DELETE CASCADE;
ALTER TABLE comments ADD CONSTRAINT chk_comments_thread CHECK (
    (parent_id IS NULL AND root_id IS NULL AND depth = 0)
    OR (parent_id IS NOT NULL AND root_id IS NOT NULL AND depth > 0));

CREATE INDEX idx_comments_root ON comments (root_id);
