-- Paddy App trader ledger and trade documents, migration 0002.
-- PostgreSQL 15+. Apply after 0001_core_schema.sql.
BEGIN;

CREATE TABLE godowns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    name TEXT NOT NULL CHECK (length(trim(name)) > 0),
    location_text TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_godowns_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_godowns_workspace_name UNIQUE (workspace_id, name)
);

CREATE TABLE quality_assessments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    variety TEXT,
    moisture_pct NUMERIC(7, 4)
        CHECK (moisture_pct IS NULL OR moisture_pct BETWEEN 0 AND 100),
    broken_pct NUMERIC(7, 4)
        CHECK (broken_pct IS NULL OR broken_pct BETWEEN 0 AND 100),
    foreign_matter_pct NUMERIC(7, 4)
        CHECK (foreign_matter_pct IS NULL OR foreign_matter_pct BETWEEN 0 AND 100),
    colour_notes TEXT,
    defect_notes TEXT,
    assessed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    assessed_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_quality_workspace_id UNIQUE (workspace_id, id)
);

CREATE TABLE trade_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    document_type TEXT NOT NULL CHECK (document_type IN ('purchase', 'sale')),
    document_number TEXT NOT NULL,
    party_id UUID NOT NULL,
    godown_id UUID,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    currency CHAR(3) NOT NULL DEFAULT 'PKR',
    subtotal NUMERIC(20, 2) NOT NULL DEFAULT 0 CHECK (subtotal >= 0),
    deductions NUMERIC(20, 2) NOT NULL DEFAULT 0 CHECK (deductions >= 0),
    total_amount NUMERIC(20, 2) NOT NULL DEFAULT 0 CHECK (total_amount >= 0),
    status TEXT NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'confirmed', 'cancelled')),
    notes TEXT,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    confirmed_by UUID REFERENCES users(id) ON DELETE SET NULL,
    confirmed_at TIMESTAMPTZ,
    client_mutation_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_trade_documents_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_trade_document_number UNIQUE
        (workspace_id, document_type, document_number),
    CONSTRAINT uq_trade_document_mutation UNIQUE
        (workspace_id, client_mutation_id),
    CONSTRAINT fk_trade_party_same_workspace
        FOREIGN KEY (workspace_id, party_id)
        REFERENCES parties(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_trade_godown_same_workspace
        FOREIGN KEY (workspace_id, godown_id)
        REFERENCES godowns(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT ck_trade_deductions_not_above_subtotal
        CHECK (deductions <= subtotal),
    CONSTRAINT ck_trade_confirmation_fields
        CHECK (
            (status = 'confirmed' AND confirmed_at IS NOT NULL AND confirmed_by IS NOT NULL)
            OR status <> 'confirmed'
        )
);

CREATE INDEX ix_trade_documents_workspace_date
    ON trade_documents(workspace_id, occurred_at DESC);
CREATE INDEX ix_trade_documents_workspace_party
    ON trade_documents(workspace_id, party_id, occurred_at DESC);
CREATE INDEX ix_trade_documents_workspace_status
    ON trade_documents(workspace_id, status, document_type);

CREATE TABLE trade_document_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL,
    document_id UUID NOT NULL,
    line_number INTEGER NOT NULL CHECK (line_number > 0),
    item_description TEXT NOT NULL,
    variety TEXT,
    quantity NUMERIC(20, 6) NOT NULL CHECK (quantity > 0),
    unit_id UUID NOT NULL,
    unit_factor_snapshot NUMERIC(24, 10)
        CHECK (unit_factor_snapshot IS NULL OR unit_factor_snapshot > 0),
    rate NUMERIC(20, 6) NOT NULL CHECK (rate >= 0),
    rate_unit_id UUID NOT NULL,
    line_amount NUMERIC(20, 2) NOT NULL CHECK (line_amount >= 0),
    quality_assessment_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_trade_lines_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_trade_lines_number UNIQUE (workspace_id, document_id, line_number),
    CONSTRAINT fk_trade_line_document_same_workspace
        FOREIGN KEY (workspace_id, document_id)
        REFERENCES trade_documents(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_trade_line_quantity_unit_same_workspace
        FOREIGN KEY (workspace_id, unit_id)
        REFERENCES unit_definitions(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_trade_line_rate_unit_same_workspace
        FOREIGN KEY (workspace_id, rate_unit_id)
        REFERENCES unit_definitions(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_trade_line_quality_same_workspace
        FOREIGN KEY (workspace_id, quality_assessment_id)
        REFERENCES quality_assessments(workspace_id, id) ON DELETE RESTRICT
);

CREATE INDEX ix_trade_lines_document
    ON trade_document_lines(workspace_id, document_id);

CREATE TABLE ledger_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    account_code TEXT NOT NULL,
    account_name TEXT NOT NULL,
    account_type TEXT NOT NULL
        CHECK (account_type IN ('asset', 'liability', 'equity', 'income', 'expense')),
    normal_balance TEXT NOT NULL CHECK (normal_balance IN ('debit', 'credit')),
    linked_party_id UUID,
    is_system BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_ledger_accounts_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_ledger_accounts_code UNIQUE (workspace_id, account_code),
    CONSTRAINT fk_ledger_account_party_same_workspace
        FOREIGN KEY (workspace_id, linked_party_id)
        REFERENCES parties(workspace_id, id) ON DELETE RESTRICT
);

CREATE TABLE journal_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    entry_number TEXT NOT NULL,
    entry_date DATE NOT NULL DEFAULT CURRENT_DATE,
    description TEXT NOT NULL,
    source_type TEXT,
    source_id UUID,
    status TEXT NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'posted', 'reversed')),
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    posted_by UUID REFERENCES users(id) ON DELETE SET NULL,
    posted_at TIMESTAMPTZ,
    client_mutation_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_journal_entries_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_journal_entry_number UNIQUE (workspace_id, entry_number),
    CONSTRAINT uq_journal_entry_mutation UNIQUE (workspace_id, client_mutation_id),
    CONSTRAINT ck_journal_posted_fields
        CHECK ((status = 'posted' AND posted_at IS NOT NULL AND posted_by IS NOT NULL)
               OR status <> 'posted')
);

CREATE INDEX ix_journal_entries_date
    ON journal_entries(workspace_id, entry_date DESC);
CREATE INDEX ix_journal_entries_source
    ON journal_entries(workspace_id, source_type, source_id);

CREATE TABLE journal_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL,
    journal_entry_id UUID NOT NULL,
    line_number INTEGER NOT NULL CHECK (line_number > 0),
    account_id UUID NOT NULL,
    currency CHAR(3) NOT NULL DEFAULT 'PKR',
    debit NUMERIC(20, 2) NOT NULL DEFAULT 0 CHECK (debit >= 0),
    credit NUMERIC(20, 2) NOT NULL DEFAULT 0 CHECK (credit >= 0),
    party_id UUID,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_journal_lines_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_journal_line_number UNIQUE
        (workspace_id, journal_entry_id, line_number),
    CONSTRAINT ck_journal_line_one_side
        CHECK ((debit > 0 AND credit = 0) OR (credit > 0 AND debit = 0)),
    CONSTRAINT fk_journal_line_entry_same_workspace
        FOREIGN KEY (workspace_id, journal_entry_id)
        REFERENCES journal_entries(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_journal_line_account_same_workspace
        FOREIGN KEY (workspace_id, account_id)
        REFERENCES ledger_accounts(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_journal_line_party_same_workspace
        FOREIGN KEY (workspace_id, party_id)
        REFERENCES parties(workspace_id, id) ON DELETE RESTRICT
);

CREATE INDEX ix_journal_lines_account
    ON journal_lines(workspace_id, account_id, journal_entry_id);
CREATE INDEX ix_journal_lines_party
    ON journal_lines(workspace_id, party_id) WHERE party_id IS NOT NULL;

CREATE FUNCTION app_private.assert_journal_entry_balanced()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    target_entry_id UUID;
    entry_status TEXT;
    line_count BIGINT;
    currency_count BIGINT;
    debit_total NUMERIC(20, 2);
    credit_total NUMERIC(20, 2);
BEGIN
    IF TG_TABLE_NAME = 'journal_entries' THEN
        target_entry_id := COALESCE(NEW.id, OLD.id);
    ELSE
        target_entry_id := COALESCE(NEW.journal_entry_id, OLD.journal_entry_id);
    END IF;

    SELECT status INTO entry_status
    FROM journal_entries
    WHERE id = target_entry_id;

    IF entry_status IS DISTINCT FROM 'posted' THEN
        RETURN NULL;
    END IF;

    SELECT COUNT(*), COUNT(DISTINCT currency),
           COALESCE(SUM(debit), 0), COALESCE(SUM(credit), 0)
      INTO line_count, currency_count, debit_total, credit_total
    FROM journal_lines
    WHERE journal_entry_id = target_entry_id;

    IF line_count < 2 OR currency_count <> 1 OR debit_total <> credit_total THEN
        RAISE EXCEPTION 'Posted journal entry % must have at least two lines and equal debit/credit totals in one currency',
            target_entry_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER journal_entry_must_balance
AFTER INSERT OR UPDATE OR DELETE ON journal_entries
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION app_private.assert_journal_entry_balanced();

CREATE CONSTRAINT TRIGGER journal_lines_must_balance
AFTER INSERT OR UPDATE OR DELETE ON journal_lines
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION app_private.assert_journal_entry_balanced();

CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    payment_number TEXT NOT NULL,
    party_id UUID NOT NULL,
    direction TEXT NOT NULL CHECK (direction IN ('received', 'paid')),
    amount NUMERIC(20, 2) NOT NULL CHECK (amount > 0),
    currency CHAR(3) NOT NULL DEFAULT 'PKR',
    method TEXT NOT NULL
        CHECK (method IN ('cash', 'bank', 'mobile_wallet', 'cheque', 'other')),
    paid_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    reference TEXT,
    notes TEXT,
    status TEXT NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'confirmed', 'cancelled')),
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    confirmed_by UUID REFERENCES users(id) ON DELETE SET NULL,
    confirmed_at TIMESTAMPTZ,
    client_mutation_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_payments_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_payment_number UNIQUE (workspace_id, payment_number),
    CONSTRAINT uq_payment_mutation UNIQUE (workspace_id, client_mutation_id),
    CONSTRAINT fk_payment_party_same_workspace
        FOREIGN KEY (workspace_id, party_id)
        REFERENCES parties(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT ck_payment_confirmation_fields
        CHECK (
            (status = 'confirmed' AND confirmed_at IS NOT NULL AND confirmed_by IS NOT NULL)
            OR status <> 'confirmed'
        )
);

CREATE INDEX ix_payments_workspace_party_date
    ON payments(workspace_id, party_id, paid_at DESC);

CREATE TABLE payment_allocations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL,
    payment_id UUID NOT NULL,
    trade_document_id UUID NOT NULL,
    allocated_amount NUMERIC(20, 2) NOT NULL CHECK (allocated_amount > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_payment_allocations_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_payment_document_allocation UNIQUE
        (workspace_id, payment_id, trade_document_id),
    CONSTRAINT fk_allocation_payment_same_workspace
        FOREIGN KEY (workspace_id, payment_id)
        REFERENCES payments(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_allocation_document_same_workspace
        FOREIGN KEY (workspace_id, trade_document_id)
        REFERENCES trade_documents(workspace_id, id) ON DELETE RESTRICT
);

CREATE INDEX ix_payment_allocations_document
    ON payment_allocations(workspace_id, trade_document_id);

CREATE FUNCTION app_private.validate_payment_allocation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $body$
DECLARE
    payment_party UUID;
    payment_direction TEXT;
    payment_status TEXT;
    document_party UUID;
    v_document_type TEXT;
    document_status TEXT;
BEGIN
    SELECT party_id, direction, status
      INTO payment_party, payment_direction, payment_status
    FROM payments
    WHERE id = NEW.payment_id AND workspace_id = NEW.workspace_id;

    SELECT party_id, document_type, status
      INTO document_party, v_document_type, document_status
    FROM trade_documents
    WHERE id = NEW.trade_document_id AND workspace_id = NEW.workspace_id;

    IF payment_party IS DISTINCT FROM document_party THEN
        RAISE EXCEPTION 'Payment and trade document must belong to the same party'
            USING ERRCODE = '23514';
    END IF;

    IF (payment_direction = 'received' AND v_document_type <> 'sale')
       OR (payment_direction = 'paid' AND v_document_type <> 'purchase') THEN
        RAISE EXCEPTION 'Payment direction does not match trade document type'
            USING ERRCODE = '23514';
    END IF;

    IF payment_status = 'cancelled' OR document_status <> 'confirmed' THEN
        RAISE EXCEPTION 'Only active payments can be allocated to confirmed documents'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$body$;

CREATE TRIGGER payment_allocation_party_and_document_check
BEFORE INSERT OR UPDATE ON payment_allocations
FOR EACH ROW EXECUTE FUNCTION app_private.validate_payment_allocation();

CREATE FUNCTION app_private.assert_payment_allocations_within_amount()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    target_payment_id UUID;
    payment_amount NUMERIC(20, 2);
    allocated_total NUMERIC(20, 2);
BEGIN
    IF TG_TABLE_NAME = 'payments' THEN
        target_payment_id := COALESCE(NEW.id, OLD.id);
    ELSE
        target_payment_id := COALESCE(NEW.payment_id, OLD.payment_id);
    END IF;

    SELECT amount INTO payment_amount
    FROM payments
    WHERE id = target_payment_id;

    IF payment_amount IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT COALESCE(SUM(allocated_amount), 0) INTO allocated_total
    FROM payment_allocations
    WHERE payment_id = target_payment_id;

    IF allocated_total > payment_amount THEN
        RAISE EXCEPTION 'Payment % allocations exceed payment amount', target_payment_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER payment_allocations_cannot_exceed_payment
AFTER INSERT OR UPDATE OR DELETE ON payment_allocations
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION app_private.assert_payment_allocations_within_amount();

CREATE CONSTRAINT TRIGGER payment_amount_covers_allocations
AFTER UPDATE ON payments
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION app_private.assert_payment_allocations_within_amount();

-- Apply workspace membership isolation to every new trader-domain table.
DO $$
DECLARE
    table_name TEXT;
BEGIN
    FOREACH table_name IN ARRAY ARRAY[
        'godowns', 'quality_assessments', 'trade_documents',
        'trade_document_lines', 'ledger_accounts', 'journal_entries',
        'journal_lines', 'payments', 'payment_allocations'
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
