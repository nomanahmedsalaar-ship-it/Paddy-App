-- Paddy App financial record immutability safeguards, migration 0007.
-- Corrections to posted/confirmed records must be represented by new
-- compensating records; historical source rows are never edited in place.
BEGIN;

CREATE FUNCTION app_private.reject_posted_financial_mutation()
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
        WHERE id = OLD.payment_id;

        IF parent_status IN ('confirmed', 'cancelled') THEN
            RAISE EXCEPTION 'Allocations of a confirmed/cancelled payment are immutable'
                USING ERRCODE = '55000';
        END IF;

        IF TG_OP = 'UPDATE' THEN
            SELECT status INTO parent_status
            FROM payments
            WHERE id = NEW.payment_id;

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

CREATE TRIGGER journal_entries_immutable_after_posting
BEFORE UPDATE OR DELETE ON journal_entries
FOR EACH ROW EXECUTE FUNCTION app_private.reject_posted_financial_mutation();

CREATE TRIGGER journal_lines_immutable_after_posting
BEFORE INSERT OR UPDATE OR DELETE ON journal_lines
FOR EACH ROW EXECUTE FUNCTION app_private.reject_posted_financial_mutation();

CREATE TRIGGER trade_documents_immutable_after_confirmation
BEFORE UPDATE OR DELETE ON trade_documents
FOR EACH ROW EXECUTE FUNCTION app_private.reject_posted_financial_mutation();

CREATE TRIGGER trade_document_lines_immutable_after_confirmation
BEFORE INSERT OR UPDATE OR DELETE ON trade_document_lines
FOR EACH ROW EXECUTE FUNCTION app_private.reject_posted_financial_mutation();

CREATE TRIGGER payments_immutable_after_confirmation
BEFORE UPDATE OR DELETE ON payments
FOR EACH ROW EXECUTE FUNCTION app_private.reject_posted_financial_mutation();

CREATE TRIGGER payment_allocations_immutable_after_confirmation
BEFORE UPDATE OR DELETE ON payment_allocations
FOR EACH ROW EXECUTE FUNCTION app_private.reject_posted_financial_mutation();

COMMIT;
