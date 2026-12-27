-- pending_key holds the conversation while the offer waits for an answer, and is null afterwards:
-- its unique constraint allows one pending offer per conversation.
CREATE TABLE offers (
    id UUID PRIMARY KEY,
    conversation_id UUID NOT NULL,
    author_id UUID NOT NULL,
    previous_offer_id UUID,
    entry_number INTEGER NOT NULL,
    amount NUMERIC(12, 2) NOT NULL,
    move_in_date DATE,
    status VARCHAR(16) NOT NULL,
    pending_key UUID UNIQUE,
    version BIGINT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    settled_at TIMESTAMP WITH TIME ZONE,
    CONSTRAINT fk_offers_conversation FOREIGN KEY (conversation_id) REFERENCES conversations (id) ON DELETE CASCADE,
    CONSTRAINT fk_offers_author FOREIGN KEY (author_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_offers_previous FOREIGN KEY (previous_offer_id) REFERENCES offers (id) ON DELETE CASCADE,
    CONSTRAINT uq_offers_conversation_number UNIQUE (conversation_id, entry_number),
    CONSTRAINT chk_offers_amount CHECK (amount > 0),
    CONSTRAINT chk_offers_state CHECK (
        (status = 'PENDING' AND pending_key IS NOT NULL AND settled_at IS NULL)
        OR (status IN ('ACCEPTED', 'REFUSED', 'COUNTERED', 'EXPIRED', 'CANCELLED')
            AND pending_key IS NULL AND settled_at IS NOT NULL))
);

CREATE INDEX idx_offers_status_expires_at ON offers (status, expires_at);
CREATE INDEX idx_offers_previous ON offers (previous_offer_id);

CREATE TABLE visits (
    id UUID PRIMARY KEY,
    conversation_id UUID NOT NULL,
    author_id UUID NOT NULL,
    entry_number INTEGER NOT NULL,
    scheduled_at TIMESTAMP WITH TIME ZONE NOT NULL,
    status VARCHAR(16) NOT NULL,
    version BIGINT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_visits_conversation FOREIGN KEY (conversation_id) REFERENCES conversations (id) ON DELETE CASCADE,
    CONSTRAINT fk_visits_author FOREIGN KEY (author_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT uq_visits_conversation_number UNIQUE (conversation_id, entry_number),
    CONSTRAINT chk_visits_status CHECK (status IN ('PROPOSED', 'CONFIRMED', 'CANCELLED'))
);
