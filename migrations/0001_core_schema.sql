-- Paddy App core schema, migration 0001.
-- PostgreSQL 15+. Apply with a migration/owner role; runtime app role must not
-- own these tables and must not have BYPASSRLS.
BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    display_name TEXT,
    preferred_locale TEXT NOT NULL DEFAULT 'ur'
        CHECK (preferred_locale IN ('sd', 'ur', 'en', 'roman-ur')),
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'disabled', 'deletion_pending')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    last_login_at TIMESTAMPTZ
);

CREATE TABLE auth_identities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider TEXT NOT NULL CHECK (provider = 'google'),
    provider_subject TEXT NOT NULL,
    email TEXT,
    email_verified BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_auth_provider_subject UNIQUE (provider, provider_subject),
    CONSTRAINT uq_auth_identity_user_provider UNIQUE (user_id, provider)
);

CREATE INDEX ix_auth_identities_user_id ON auth_identities(user_id);

CREATE TABLE workspaces (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL CHECK (length(trim(name)) > 0),
    workspace_type TEXT NOT NULL
        CHECK (workspace_type IN ('farmer', 'trader', 'mixed')),
    owner_user_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    timezone TEXT NOT NULL DEFAULT 'Asia/Karachi',
    default_currency CHAR(3) NOT NULL DEFAULT 'PKR',
    settings JSONB NOT NULL DEFAULT '{}'::jsonb
        CHECK (jsonb_typeof(settings) = 'object'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ,
    CONSTRAINT uq_workspaces_id_id UNIQUE (id)
);

CREATE TABLE workspace_members (
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    role TEXT NOT NULL
        CHECK (role IN ('owner', 'manager', 'accountant', 'munshi',
                        'staff', 'viewer', 'farmer_collaborator')),
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('invited', 'active', 'suspended', 'removed')),
    invited_by UUID REFERENCES users(id) ON DELETE SET NULL,
    joined_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (workspace_id, user_id)
);

CREATE INDEX ix_workspace_members_user_status
    ON workspace_members(user_id, status);

CREATE TABLE unit_definitions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    code TEXT NOT NULL CHECK (length(trim(code)) > 0),
    display_name TEXT NOT NULL,
    dimension TEXT NOT NULL
        CHECK (dimension IN ('mass', 'area', 'volume', 'count', 'time', 'other')),
    base_unit_code TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_unit_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_unit_workspace_code UNIQUE (workspace_id, code)
);

CREATE TABLE unit_conversions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    from_unit_id UUID NOT NULL,
    to_unit_id UUID NOT NULL,
    factor NUMERIC(24, 10) NOT NULL CHECK (factor > 0),
    effective_from DATE NOT NULL DEFAULT CURRENT_DATE,
    effective_to DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    CONSTRAINT fk_conversion_from_unit
        FOREIGN KEY (workspace_id, from_unit_id)
        REFERENCES unit_definitions(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_conversion_to_unit
        FOREIGN KEY (workspace_id, to_unit_id)
        REFERENCES unit_definitions(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT ck_conversion_dates
        CHECK (effective_to IS NULL OR effective_to >= effective_from),
    CONSTRAINT ck_conversion_not_identity CHECK (from_unit_id <> to_unit_id)
);

CREATE INDEX ix_unit_conversions_lookup
    ON unit_conversions(workspace_id, from_unit_id, to_unit_id, effective_from);

CREATE TABLE parties (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    party_type TEXT NOT NULL
        CHECK (party_type IN ('farmer', 'supplier', 'buyer', 'agent',
                              'customer', 'other')),
    display_name TEXT NOT NULL CHECK (length(trim(display_name)) > 0),
    phone TEXT,
    address_text TEXT,
    linked_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ,
    CONSTRAINT uq_parties_workspace_id UNIQUE (workspace_id, id)
);

CREATE INDEX ix_parties_workspace_name ON parties(workspace_id, display_name);
CREATE INDEX ix_parties_workspace_phone ON parties(workspace_id, phone)
    WHERE phone IS NOT NULL;

CREATE TABLE farms (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    farmer_party_id UUID NOT NULL,
    name TEXT NOT NULL,
    location_text TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_farms_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT fk_farms_farmer_same_workspace
        FOREIGN KEY (workspace_id, farmer_party_id)
        REFERENCES parties(workspace_id, id) ON DELETE RESTRICT
);

CREATE TABLE fields (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    farm_id UUID NOT NULL,
    name TEXT NOT NULL,
    area_value NUMERIC(18, 4) NOT NULL CHECK (area_value > 0),
    area_unit_id UUID NOT NULL,
    tenure_type TEXT NOT NULL DEFAULT 'owned'
        CHECK (tenure_type IN ('owned', 'rented', 'shared', 'other')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_fields_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT fk_fields_farm_same_workspace
        FOREIGN KEY (workspace_id, farm_id)
        REFERENCES farms(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_fields_unit_same_workspace
        FOREIGN KEY (workspace_id, area_unit_id)
        REFERENCES unit_definitions(workspace_id, id) ON DELETE RESTRICT
);

CREATE TABLE crop_seasons (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    field_id UUID NOT NULL,
    crop_name TEXT NOT NULL,
    variety TEXT,
    season_label TEXT NOT NULL,
    planted_on DATE,
    expected_harvest_on DATE,
    harvested_on DATE,
    status TEXT NOT NULL DEFAULT 'planned'
        CHECK (status IN ('planned', 'growing', 'harvested', 'closed', 'cancelled')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_crop_seasons_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT fk_crop_seasons_field_same_workspace
        FOREIGN KEY (workspace_id, field_id)
        REFERENCES fields(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT ck_crop_dates
        CHECK (expected_harvest_on IS NULL OR planted_on IS NULL
               OR expected_harvest_on >= planted_on)
);

CREATE TABLE agriculture_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    crop_season_id UUID NOT NULL,
    record_type TEXT NOT NULL
        CHECK (record_type IN ('land_preparation', 'seed', 'sowing', 'irrigation',
                               'fertilizer', 'spray', 'weeding', 'labour',
                               'machinery', 'fuel', 'harvest', 'expense', 'note')),
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    description TEXT,
    quantity NUMERIC(20, 6) CHECK (quantity IS NULL OR quantity >= 0),
    unit_id UUID,
    amount NUMERIC(20, 2) CHECK (amount IS NULL OR amount >= 0),
    currency CHAR(3),
    status TEXT NOT NULL DEFAULT 'confirmed'
        CHECK (status IN ('draft', 'confirmed', 'cancelled')),
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    client_mutation_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT fk_agri_season_same_workspace
        FOREIGN KEY (workspace_id, crop_season_id)
        REFERENCES crop_seasons(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_agri_unit_same_workspace
        FOREIGN KEY (workspace_id, unit_id)
        REFERENCES unit_definitions(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT uq_agri_client_mutation UNIQUE (workspace_id, client_mutation_id),
    CONSTRAINT ck_agri_quantity_unit CHECK (quantity IS NULL OR unit_id IS NOT NULL),
    CONSTRAINT ck_agri_amount_currency CHECK (amount IS NULL OR currency IS NOT NULL)
);

CREATE INDEX ix_agriculture_records_season_date
    ON agriculture_records(workspace_id, crop_season_id, occurred_at);

-- Backend sets these transaction-locally after authenticating the user and
-- checking membership. Never accept these values as authorization from a client.
CREATE SCHEMA IF NOT EXISTS app_private;

CREATE FUNCTION app_private.current_workspace_id()
RETURNS UUID
LANGUAGE SQL STABLE
AS $$
    SELECT NULLIF(current_setting('app.current_workspace_id', TRUE), '')::UUID
$$;

CREATE FUNCTION app_private.current_user_id()
RETURNS UUID
LANGUAGE SQL STABLE
AS $$
    SELECT NULLIF(current_setting('app.current_user_id', TRUE), '')::UUID
$$;

-- Identity rows are private to the authenticated app user.
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE users FORCE ROW LEVEL SECURITY;
CREATE POLICY users_self_access ON users
    FOR ALL
    USING (id = app_private.current_user_id())
    WITH CHECK (id = app_private.current_user_id());

ALTER TABLE auth_identities ENABLE ROW LEVEL SECURITY;
ALTER TABLE auth_identities FORCE ROW LEVEL SECURITY;
CREATE POLICY auth_identities_self_access ON auth_identities
    FOR ALL
    USING (user_id = app_private.current_user_id())
    WITH CHECK (user_id = app_private.current_user_id());

-- Membership rows are visible to their own user and to the active workspace
-- context. Writes are limited to the backend-selected workspace.
ALTER TABLE workspace_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE workspace_members FORCE ROW LEVEL SECURITY;
CREATE POLICY workspace_members_select ON workspace_members
    FOR SELECT
    USING (user_id = app_private.current_user_id());
CREATE POLICY workspace_members_insert ON workspace_members
    FOR INSERT
    WITH CHECK (workspace_id = app_private.current_workspace_id());
CREATE POLICY workspace_members_update ON workspace_members
    FOR UPDATE
    USING (workspace_id = app_private.current_workspace_id())
    WITH CHECK (workspace_id = app_private.current_workspace_id());
CREATE POLICY workspace_members_delete ON workspace_members
    FOR DELETE
    USING (workspace_id = app_private.current_workspace_id());

ALTER TABLE workspaces ENABLE ROW LEVEL SECURITY;
ALTER TABLE workspaces FORCE ROW LEVEL SECURITY;
CREATE POLICY workspaces_member_access ON workspaces
    FOR SELECT
    USING (
        id = app_private.current_workspace_id()
        AND EXISTS (
            SELECT 1 FROM workspace_members wm
            WHERE wm.workspace_id = workspaces.id
              AND wm.user_id = app_private.current_user_id()
              AND wm.status = 'active'
        )
    );
CREATE POLICY workspaces_backend_insert ON workspaces
    FOR INSERT
    WITH CHECK (id = app_private.current_workspace_id());
CREATE POLICY workspaces_backend_update ON workspaces
    FOR UPDATE
    USING (id = app_private.current_workspace_id())
    WITH CHECK (id = app_private.current_workspace_id());
CREATE POLICY workspaces_backend_delete ON workspaces
    FOR DELETE
    USING (id = app_private.current_workspace_id());

-- Apply the same workspace boundary to every business-data table.
DO $$
DECLARE
    table_name TEXT;
BEGIN
    FOREACH table_name IN ARRAY ARRAY[
        'unit_definitions', 'unit_conversions', 'parties', 'farms',
        'fields', 'crop_seasons', 'agriculture_records'
    ]
    LOOP
        EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY', table_name);
        EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY', table_name);
        EXECUTE format(
            'CREATE POLICY workspace_member_isolation ON %I
             USING (
                 workspace_id = app_private.current_workspace_id()
                 AND EXISTS (
                     SELECT 1 FROM workspace_members wm
                     WHERE wm.workspace_id = %I.workspace_id
                       AND wm.user_id = app_private.current_user_id()
                       AND wm.status = %L
                 )
             )
             WITH CHECK (
                 workspace_id = app_private.current_workspace_id()
                 AND EXISTS (
                     SELECT 1 FROM workspace_members wm
                     WHERE wm.workspace_id = %I.workspace_id
                       AND wm.user_id = app_private.current_user_id()
                       AND wm.status = %L
                 )
             )',
            table_name, table_name, 'active', table_name, 'active'
        );
    END LOOP;
END $$;

COMMIT;
