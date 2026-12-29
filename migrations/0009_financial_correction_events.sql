-- Paddy App append-only financial correction events, migration 0009.
-- Apply after 0008_payment_allocation_concurrency.sql.
-- Existing payment_allocations remain in place during the expand/verify phase.
BEGIN;

CREATE TABLE payment_allocation_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    payment_id UUID NOT NULL,
    trade_document_id UUID NOT NULL,
    event_type TEXT NOT NULL CHECK (event_type IN ('allocate', 'reverse')),
    amount NUMERIC(20, 2) NOT NULL CHECK (amount > 0),
    reverses_event_id UUID,
    client_mutation_id UUID NOT NULL,
    actor_user_id UUID REFERENCES users(id) ON DELETE RESTRICT,
    reason TEXT,
    source TEXT NOT NULL DEFAULT 'user'
        CHECK (source IN ('user', 'legacy_backfill')),
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_payment_allocation_events_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_payment_allocation_events_mutation
        UNIQUE (workspace_id, client_mutation_id),
    CONSTRAINT fk_allocation_event_payment
        FOREIGN KEY (workspace_id, payment_id)
        REFERENCES payments(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_allocation_event_document
        FOREIGN KEY (workspace_id, trade_document_id)
        REFERENCES trade_documents(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_allocation_event_reversal_target
        FOREIGN KEY (workspace_id, reverses_event_id)
        REFERENCES payment_allocation_events(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT ck_allocation_event_shape CHECK (
        (event_type = 'allocate' AND reverses_event_id IS NULL)
        OR (event_type = 'reverse' AND reverses_event_id IS NOT NULL)
    ),
    CONSTRAINT ck_allocation_event_actor_source CHECK (
        (source = 'user' AND actor_user_id IS NOT NULL)
        OR (source = 'legacy_backfill' AND actor_user_id IS NULL)
    ),
    CONSTRAINT ck_allocation_event_reason CHECK (
        source = 'legacy_backfill' OR length(trim(COALESCE(reason, ''))) > 0
    )
);

CREATE INDEX ix_allocation_events_payment
    ON payment_allocation_events(workspace_id, payment_id, occurred_at, id);
CREATE INDEX ix_allocation_events_document
    ON payment_allocation_events(workspace_id, trade_document_id, occurred_at, id);
CREATE INDEX ix_allocation_events_reversal_target
    ON payment_allocation_events(workspace_id, reverses_event_id)
    WHERE reverses_event_id IS NOT NULL;

-- Deterministic IDs make this one-time backfill safely repeatable.
INSERT INTO payment_allocation_events (
    id, workspace_id, payment_id, trade_document_id, event_type,
    amount, client_mutation_id, actor_user_id, reason, source, occurred_at
)
SELECT
    md5('paddy-legacy-allocation-event:' || pa.id::text)::uuid,
    pa.workspace_id, pa.payment_id, pa.trade_document_id, 'allocate',
    pa.allocated_amount,
    md5('paddy-legacy-allocation-mutation:' || pa.id::text)::uuid,
    NULL,
    'Imported from immutable legacy payment_allocations row ' || pa.id::text,
    'legacy_backfill',
    pa.created_at
FROM payment_allocations pa
ON CONFLICT (workspace_id, client_mutation_id) DO NOTHING;

-- Check the backfill is a one-to-one, amount-preserving projection.
DO $$
DECLARE
    legacy_count BIGINT;
    event_count BIGINT;
    legacy_total NUMERIC(20, 2);
    event_total NUMERIC(20, 2);
    payment_mismatches BIGINT;
    document_mismatches BIGINT;
BEGIN
    SELECT COUNT(*), COALESCE(SUM(allocated_amount), 0)
      INTO legacy_count, legacy_total
    FROM payment_allocations;

    SELECT COUNT(*), COALESCE(SUM(amount), 0)
      INTO event_count, event_total
    FROM payment_allocation_events
    WHERE source = 'legacy_backfill' AND event_type = 'allocate';

    IF legacy_count <> event_count OR legacy_total <> event_total THEN
        RAISE EXCEPTION
            'Legacy allocation backfill mismatch: rows % vs %, totals % vs %',
            legacy_count, event_count, legacy_total, event_total
            USING ERRCODE = '23514';
    END IF;

    -- Global totals can hide allocations assigned to the wrong parent. Verify
    -- the projection independently for every payment and every document.
    SELECT COUNT(*) INTO payment_mismatches
    FROM (
        SELECT payment_id, SUM(amount) AS amount
        FROM payment_allocation_events
        WHERE source = 'legacy_backfill' AND event_type = 'allocate'
        GROUP BY payment_id
    ) events
    FULL JOIN (
        SELECT payment_id, SUM(allocated_amount) AS amount
        FROM payment_allocations
        GROUP BY payment_id
    ) legacy USING (payment_id)
    WHERE events.amount IS DISTINCT FROM legacy.amount;

    SELECT COUNT(*) INTO document_mismatches
    FROM (
        SELECT trade_document_id, SUM(amount) AS amount
        FROM payment_allocation_events
        WHERE source = 'legacy_backfill' AND event_type = 'allocate'
        GROUP BY trade_document_id
    ) events
    FULL JOIN (
        SELECT trade_document_id, SUM(allocated_amount) AS amount
        FROM payment_allocations
        GROUP BY trade_document_id
    ) legacy USING (trade_document_id)
    WHERE events.amount IS DISTINCT FROM legacy.amount;

    IF payment_mismatches <> 0 OR document_mismatches <> 0 THEN
        RAISE EXCEPTION
            'Legacy allocation backfill parent mismatch: payments %, documents %',
            payment_mismatches, document_mismatches
            USING ERRCODE = '23514';
    END IF;
END;
$$;

CREATE FUNCTION app_private.validate_payment_allocation_event()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $event$
DECLARE
    p_party UUID;
    p_direction TEXT;
    p_status TEXT;
    p_amount NUMERIC(20, 2);
    p_currency CHAR(3);
    d_currency CHAR(3);
    d_party UUID;
    d_type TEXT;
    d_status TEXT;
    d_total NUMERIC(20, 2);
    net_payment NUMERIC(20, 2);
    net_document NUMERIC(20, 2);
    original_event payment_allocation_events%ROWTYPE;
    already_reversed NUMERIC(20, 2);
BEGIN
    -- Consistent lock order: payment first, then trade document.
    SELECT party_id, direction, status, amount, currency
      INTO p_party, p_direction, p_status, p_amount, p_currency
    FROM payments
    WHERE workspace_id = NEW.workspace_id AND id = NEW.payment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Payment does not exist in this workspace'
            USING ERRCODE = '23503';
    END IF;

    SELECT party_id, document_type, status, total_amount, currency
      INTO d_party, d_type, d_status, d_total, d_currency
    FROM trade_documents
    WHERE workspace_id = NEW.workspace_id AND id = NEW.trade_document_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Trade document does not exist in this workspace'
            USING ERRCODE = '23503';
    END IF;

    IF p_party IS DISTINCT FROM d_party
       OR (p_direction = 'received' AND d_type <> 'sale')
       OR (p_direction = 'paid' AND d_type <> 'purchase') THEN
        RAISE EXCEPTION 'Payment and document party/direction do not match'
            USING ERRCODE = '23514';
    END IF;

    IF p_currency IS DISTINCT FROM d_currency THEN
        RAISE EXCEPTION 'Payment and trade document currencies must match'
            USING ERRCODE = '23514';
    END IF;

    IF p_status <> 'confirmed' OR d_status <> 'confirmed' THEN
        RAISE EXCEPTION 'Allocation events require confirmed payment and document'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.event_type = 'allocate' THEN
        IF NEW.reverses_event_id IS NOT NULL THEN
            RAISE EXCEPTION 'Allocation events cannot reference a reversal target'
                USING ERRCODE = '23514';
        END IF;

        SELECT COALESCE(SUM(
            CASE WHEN event_type = 'allocate' THEN amount ELSE -amount END
        ), 0)
          INTO net_payment
        FROM payment_allocation_events
        WHERE workspace_id = NEW.workspace_id
          AND payment_id = NEW.payment_id;

        IF net_payment + NEW.amount > p_amount THEN
            RAISE EXCEPTION 'Payment allocation events exceed payment amount'
                USING ERRCODE = '23514';
        END IF;

        SELECT COALESCE(SUM(
            CASE WHEN event_type = 'allocate' THEN amount ELSE -amount END
        ), 0)
          INTO net_document
        FROM payment_allocation_events
        WHERE workspace_id = NEW.workspace_id
          AND trade_document_id = NEW.trade_document_id;

        IF net_document + NEW.amount > d_total THEN
            RAISE EXCEPTION 'Payment allocation events exceed document total'
                USING ERRCODE = '23514';
        END IF;
    ELSE
        SELECT * INTO original_event
        FROM payment_allocation_events
        WHERE workspace_id = NEW.workspace_id
          AND id = NEW.reverses_event_id
        FOR UPDATE;

        IF NOT FOUND OR original_event.event_type <> 'allocate'
           OR original_event.payment_id <> NEW.payment_id
           OR original_event.trade_document_id <> NEW.trade_document_id THEN
            RAISE EXCEPTION 'Reversal must target an allocation for the same payment and document'
                USING ERRCODE = '23514';
        END IF;

        SELECT COALESCE(SUM(amount), 0)
          INTO already_reversed
        FROM payment_allocation_events
        WHERE workspace_id = NEW.workspace_id
          AND event_type = 'reverse'
          AND reverses_event_id = NEW.reverses_event_id;

        IF already_reversed + NEW.amount > original_event.amount THEN
            RAISE EXCEPTION 'Reversal exceeds the allocation remaining amount'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END;
$event$;

CREATE TRIGGER payment_allocation_event_validate
BEFORE INSERT ON payment_allocation_events
FOR EACH ROW EXECUTE FUNCTION app_private.validate_payment_allocation_event();

CREATE FUNCTION app_private.reject_payment_allocation_event_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $immutable$
BEGIN
    RAISE EXCEPTION 'Payment allocation events are append-only'
        USING ERRCODE = '55000';
END;
$immutable$;

CREATE TRIGGER payment_allocation_events_are_immutable
BEFORE UPDATE OR DELETE ON payment_allocation_events
FOR EACH ROW EXECUTE FUNCTION app_private.reject_payment_allocation_event_mutation();

ALTER TABLE payment_allocation_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE payment_allocation_events FORCE ROW LEVEL SECURITY;
CREATE POLICY payment_allocation_events_member_select
    ON payment_allocation_events FOR SELECT
    USING (
        workspace_id = app_private.current_workspace_id()
        AND EXISTS (
            SELECT 1 FROM workspace_members wm
            WHERE wm.workspace_id = payment_allocation_events.workspace_id
              AND wm.user_id = app_private.current_user_id()
              AND wm.status = 'active'
        )
    );
CREATE POLICY payment_allocation_events_actor_insert
    ON payment_allocation_events FOR INSERT
    WITH CHECK (
        workspace_id = app_private.current_workspace_id()
        AND source = 'user'
        AND actor_user_id = app_private.current_user_id()
        AND EXISTS (
            SELECT 1 FROM workspace_members wm
            WHERE wm.workspace_id = payment_allocation_events.workspace_id
              AND wm.user_id = app_private.current_user_id()
              AND wm.status = 'active'
        )
    );

-- A journal correction is a new, separately posted entry. The original entry
-- remains posted and immutable; only one direct reversal may reference it.
ALTER TABLE journal_entries
    ADD COLUMN reversal_of_id UUID,
    ADD CONSTRAINT fk_journal_reversal_same_workspace
        FOREIGN KEY (workspace_id, reversal_of_id)
        REFERENCES journal_entries(workspace_id, id) ON DELETE RESTRICT,
    ADD CONSTRAINT ck_journal_reversal_not_self
        CHECK (reversal_of_id IS NULL OR reversal_of_id <> id);

CREATE UNIQUE INDEX uq_journal_entries_single_reversal
    ON journal_entries(workspace_id, reversal_of_id)
    WHERE reversal_of_id IS NOT NULL;

ALTER TABLE audit_events
    ADD COLUMN reason TEXT,
    ADD COLUMN client_mutation_id UUID;

CREATE UNIQUE INDEX uq_audit_events_mutation
    ON audit_events(workspace_id, client_mutation_id)
    WHERE client_mutation_id IS NOT NULL;

COMMIT;
