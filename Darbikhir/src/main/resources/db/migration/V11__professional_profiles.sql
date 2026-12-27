CREATE TABLE professional_profiles (
    user_id UUID PRIMARY KEY,
    agency_name VARCHAR(120),
    activity_zone VARCHAR(200),
    presentation VARCHAR(1000),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT fk_professional_profiles_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
);
