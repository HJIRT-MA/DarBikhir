-- One conversation per listing and seeker. Messages, offers and visits share the numbering of their
-- conversation: last_number is incremented while the row is locked, so numbers follow the real order.
CREATE TABLE conversations (
    id UUID PRIMARY KEY,
    listing_id UUID NOT NULL,
    seeker_id UUID NOT NULL,
    owner_id UUID NOT NULL,
    last_number INTEGER DEFAULT 0 NOT NULL,
    seeker_read_number INTEGER DEFAULT 0 NOT NULL,
    owner_read_number INTEGER DEFAULT 0 NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    last_activity_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_conversations_listing FOREIGN KEY (listing_id) REFERENCES listings (id) ON DELETE CASCADE,
    CONSTRAINT fk_conversations_seeker FOREIGN KEY (seeker_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_conversations_owner FOREIGN KEY (owner_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT uq_conversations_listing_seeker UNIQUE (listing_id, seeker_id),
    CONSTRAINT chk_conversations_two_members CHECK (seeker_id <> owner_id)
);

CREATE INDEX idx_conversations_seeker ON conversations (seeker_id, last_activity_at);
CREATE INDEX idx_conversations_owner ON conversations (owner_id, last_activity_at);

CREATE TABLE messages (
    id UUID PRIMARY KEY,
    conversation_id UUID NOT NULL,
    sender_id UUID NOT NULL,
    entry_number INTEGER NOT NULL,
    body VARCHAR(2000) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_messages_conversation FOREIGN KEY (conversation_id) REFERENCES conversations (id) ON DELETE CASCADE,
    CONSTRAINT fk_messages_sender FOREIGN KEY (sender_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT uq_messages_conversation_number UNIQUE (conversation_id, entry_number)
);

CREATE TABLE contact_blocks (
    blocker_id UUID NOT NULL,
    blocked_id UUID NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL,
    PRIMARY KEY (blocker_id, blocked_id),
    CONSTRAINT fk_contact_blocks_blocker FOREIGN KEY (blocker_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_contact_blocks_blocked FOREIGN KEY (blocked_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_contact_blocks_other CHECK (blocker_id <> blocked_id)
);

CREATE INDEX idx_contact_blocks_blocked ON contact_blocks (blocked_id);
