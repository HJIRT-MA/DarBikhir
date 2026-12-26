-- Business roles granted by DarBikhir itself, in addition to the roles carried by the Keycloak token.
-- ADMIN is deliberately excluded: it can only be assigned in Keycloak.
CREATE TABLE user_granted_roles (
    user_id UUID NOT NULL,
    role_name VARCHAR(24) NOT NULL,
    PRIMARY KEY (user_id, role_name),
    CONSTRAINT fk_user_granted_roles_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT chk_user_granted_roles_name CHECK (role_name IN ('OWNER', 'SEMSAR'))
);
