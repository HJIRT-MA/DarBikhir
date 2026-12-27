-- Set by a moderator. It is separate from the status, which belongs to the owner.
ALTER TABLE listings ADD COLUMN hidden_at TIMESTAMP WITH TIME ZONE;
ALTER TABLE listings ADD COLUMN hidden_reason VARCHAR(500);
ALTER TABLE listings ADD CONSTRAINT chk_listings_hidden CHECK (hidden_at IS NULL OR hidden_reason IS NOT NULL);

-- open_key identifies the member and the target while the report is open, and is null afterwards:
-- its unique constraint allows one open report per member and target, and any number of settled ones.
CREATE TABLE reports (
    id UUID PRIMARY KEY,
    reporter_id UUID NOT NULL,
    post_id UUID,
    comment_id UUID,
    listing_id UUID,
    reason VARCHAR(24) NOT NULL,
    details VARCHAR(500),
    status VARCHAR(16) NOT NULL,
    open_key VARCHAR(100) UNIQUE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    decided_by UUID,
    decided_at TIMESTAMP WITH TIME ZONE,
    decision_note VARCHAR(500),
    CONSTRAINT fk_reports_reporter FOREIGN KEY (reporter_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_reports_post FOREIGN KEY (post_id) REFERENCES posts (id) ON DELETE CASCADE,
    CONSTRAINT fk_reports_comment FOREIGN KEY (comment_id) REFERENCES comments (id) ON DELETE CASCADE,
    CONSTRAINT fk_reports_listing FOREIGN KEY (listing_id) REFERENCES listings (id) ON DELETE CASCADE,
    CONSTRAINT fk_reports_decided_by FOREIGN KEY (decided_by) REFERENCES users (id) ON DELETE SET NULL,
    CONSTRAINT chk_reports_one_target CHECK (
        (CASE WHEN post_id IS NULL THEN 0 ELSE 1 END)
        + (CASE WHEN comment_id IS NULL THEN 0 ELSE 1 END)
        + (CASE WHEN listing_id IS NULL THEN 0 ELSE 1 END) = 1),
    CONSTRAINT chk_reports_state CHECK (
        (status = 'OPEN' AND open_key IS NOT NULL AND decided_at IS NULL)
        OR (status IN ('DISMISSED', 'UPHELD') AND open_key IS NULL
            AND decided_at IS NOT NULL AND decision_note IS NOT NULL))
);

CREATE INDEX idx_reports_status_created_at ON reports (status, created_at);
CREATE INDEX idx_reports_reporter ON reports (reporter_id);
CREATE INDEX idx_reports_post ON reports (post_id);
CREATE INDEX idx_reports_comment ON reports (comment_id);
CREATE INDEX idx_reports_listing ON reports (listing_id);
