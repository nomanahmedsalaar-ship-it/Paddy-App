-- Serialize allocations against the payment row so concurrent devices
-- cannot both pass the deferred payment-total check using stale sums.
BEGIN;

CREATE OR REPLACE FUNCTION app_private.validate_payment_allocation()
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
    WHERE id = NEW.payment_id AND workspace_id = NEW.workspace_id
    FOR UPDATE;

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

CREATE OR REPLACE FUNCTION app_private.assert_payment_allocations_within_amount()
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

    -- Lock the parent payment before reading the aggregate. The BEFORE
    -- allocation trigger takes this same lock, serializing competing writers.
    SELECT amount INTO payment_amount
    FROM payments
    WHERE id = target_payment_id
    FOR UPDATE;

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

-- Serialize allocation edits/deletes against payment confirmation/cancellation.
CREATE OR REPLACE FUNCTION app_private.reject_posted_financial_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $guard$
DECLARE
    parent_status TEXT;
BEGIN
    IF TG_TABLE_NAME = 'journal_entries' THEN
        IF OLD.status IN ('posted', 'reversed') THEN
            RAISE EXCEPTION 'Posted journal entries are immutable; create a correcting entry'
                USING ERRCODE = '55000';
        END IF;

    ELSIF TG_TABLE_NAME = 'journal_lines' THEN
        IF TG_OP = 'INSERT' THEN
            SELECT status INTO parent_status
            FROM journal_entries
            WHERE id = NEW.journal_entry_id FOR UPDATE;
            IF parent_status IN ('posted', 'reversed') THEN
                RAISE EXCEPTION 'Lines cannot be inserted into a posted journal entry'
                    USING ERRCODE = '55000';
            END IF;
            RETURN NEW;
        END IF;

        SELECT status INTO parent_status
        FROM journal_entries
        WHERE id = OLD.journal_entry_id FOR UPDATE;

        IF parent_status IN ('posted', 'reversed') THEN
            RAISE EXCEPTION 'Lines of a posted journal entry are immutable'
                USING ERRCODE = '55000';
        END IF;

        IF TG_OP = 'UPDATE' THEN
            SELECT status INTO parent_status
            FROM journal_entries
            WHERE id = NEW.journal_entry_id FOR UPDATE;

            IF parent_status IN ('posted', 'reversed') THEN
                RAISE EXCEPTION 'Lines cannot be moved into a posted journal entry'
                    USING ERRCODE = '55000';
            END IF;
        END IF;

    ELSIF TG_TABLE_NAME = 'trade_documents' THEN
        IF OLD.status = 'confirmed' THEN
            RAISE EXCEPTION 'Confirmed trade documents are immutable; create a correction'
                USING ERRCODE = '55000';
        END IF;

    ELSIF TG_TABLE_NAME = 'trade_document_lines' THEN
        IF TG_OP = 'INSERT' THEN
            SELECT status INTO parent_status
            FROM trade_documents
            WHERE id = NEW.document_id FOR UPDATE;
            IF parent_status = 'confirmed' THEN
                RAISE EXCEPTION 'Lines cannot be inserted into a confirmed trade document'
                    USING ERRCODE = '55000';
            END IF;
            RETURN NEW;
        END IF;

        SELECT status INTO parent_status
        FROM trade_documents
        WHERE id = OLD.document_id FOR UPDATE;

        IF parent_status = 'confirmed' THEN
            RAISE EXCEPTION 'Lines of a confirmed trade document are immutable'
                USING ERRCODE = '55000';
        END IF;

        IF TG_OP = 'UPDATE' THEN
            SELECT status INTO parent_status
            FROM trade_documents
            WHERE id = NEW.document_id FOR UPDATE;

            IF parent_status = 'confirmed' THEN
                RAISE EXCEPTION 'Lines cannot be moved into a confirmed trade document'
                    USING ERRCODE = '55000';
            END IF;
        END IF;

    ELSIF TG_TABLE_NAME = 'payments' THEN
        IF OLD.status IN ('confirmed', 'cancelled') THEN
            RAISE EXCEPTION 'Confirmed/cancelled payments are immutable; create a reversal'
                USING ERRCODE = '55000';
        END IF;

    ELSIF TG_TABLE_NAME = 'payment_allocations' THEN
        SELECT status INTO parent_status
        FROM payments
        WHERE id = OLD.payment_id FOR UPDATE;

        IF parent_status IN ('confirmed', 'cancelled') THEN
            RAISE EXCEPTION 'Allocations of a confirmed/cancelled payment are immutable'
                USING ERRCODE = '55000';
        END IF;

        IF TG_OP = 'UPDATE' THEN
            SELECT status INTO parent_status
            FROM payments
            WHERE id = NEW.payment_id FOR UPDATE;

            IF parent_status IN ('confirmed', 'cancelled') THEN
                RAISE EXCEPTION 'Allocations cannot be moved onto a confirmed/cancelled payment'
                    USING ERRCODE = '55000';
            END IF;
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$guard$;

COMMIT;
