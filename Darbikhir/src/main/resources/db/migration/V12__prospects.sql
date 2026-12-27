CREATE TABLE prospects (
    id UUID PRIMARY KEY,
    semsar_id UUID NOT NULL,
    name VARCHAR(120) NOT NULL,
    phone VARCHAR(32),
    notes VARCHAR(2000),
    stage VARCHAR(16) NOT NULL,
    listing_id UUID,
    conversation_id UUID,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_prospects_semsar FOREIGN KEY (semsar_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_prospects_listing FOREIGN KEY (listing_id) REFERENCES listings (id) ON DELETE SET NULL,
    CONSTRAINT fk_prospects_conversation FOREIGN KEY (conversation_id)
        REFERENCES conversations (id) ON DELETE SET NULL,
    CONSTRAINT chk_prospects_stage CHECK (stage IN ('NEW', 'CONTACTED', 'VISIT', 'NEGOTIATION', 'WON', 'LOST'))
);

CREATE INDEX idx_prospects_semsar ON prospects (semsar_id, stage, updated_at);
CREATE INDEX idx_prospects_listing ON prospects (listing_id);
CREATE INDEX idx_prospects_conversation ON prospects (conversation_id);
