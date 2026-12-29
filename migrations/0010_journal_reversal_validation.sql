-- Enforce that linked journal reversals are exact compensating entries.
-- The original remains posted and immutable; the reversal is a separate entry.
BEGIN;

CREATE FUNCTION app_private.assert_journal_reversal_valid()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $reversal$
DECLARE
    original_status TEXT;
    original_workspace UUID;
    original_id UUID;
    reversal_status TEXT;
    mismatch_count BIGINT;
BEGIN
    IF TG_TABLE_NAME <> 'journal_entries' THEN
        RETURN NULL;
    END IF;

    original_id := NEW.reversal_of_id;
    IF original_id IS NULL THEN
        RETURN NULL;
    END IF;

    -- Constraint trigger is deferred, so the draft reversal may be assembled
    -- with its lines before it is posted in the same transaction.
    SELECT status, workspace_id
      INTO original_status, original_workspace
    FROM journal_entries
    WHERE id = original_id
    FOR UPDATE;

    SELECT status INTO reversal_status
    FROM journal_entries
    WHERE id = NEW.id;

    IF original_status IS DISTINCT FROM 'posted'
       OR original_workspace IS DISTINCT FROM NEW.workspace_id THEN
        RAISE EXCEPTION 'A journal reversal must reference an existing posted entry in the same workspace'
            USING ERRCODE = '23514';
    END IF;

    IF reversal_status IS DISTINCT FROM 'posted' THEN
        RAISE EXCEPTION 'A journal reversal must be posted before transaction commit'
            USING ERRCODE = '23514';
    END IF;

    -- Aggregate by account, currency and party so line ordering and splitting
    -- do not matter, while every debit/credit dimension must be exactly swapped.
    SELECT COUNT(*) INTO mismatch_count
    FROM (
        (
            SELECT account_id, currency, party_id,
                   SUM(debit) AS debit_total, SUM(credit) AS credit_total
            FROM journal_lines
            WHERE workspace_id = NEW.workspace_id
              AND journal_entry_id = NEW.id
            GROUP BY account_id, currency, party_id
            EXCEPT
            SELECT account_id, currency, party_id,
                   SUM(credit) AS debit_total, SUM(debit) AS credit_total
            FROM journal_lines
            WHERE workspace_id = NEW.workspace_id
              AND journal_entry_id = original_id
            GROUP BY account_id, currency, party_id
        )
        UNION ALL
        (
            SELECT account_id, currency, party_id,
                   SUM(credit) AS debit_total, SUM(debit) AS credit_total
            FROM journal_lines
            WHERE workspace_id = NEW.workspace_id
              AND journal_entry_id = original_id
            GROUP BY account_id, currency, party_id
            EXCEPT
            SELECT account_id, currency, party_id,
                   SUM(debit) AS debit_total, SUM(credit) AS credit_total
            FROM journal_lines
            WHERE workspace_id = NEW.workspace_id
              AND journal_entry_id = NEW.id
            GROUP BY account_id, currency, party_id
        )
    ) differences;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'Journal reversal lines must exactly swap the original debit and credit amounts by account, currency and party'
            USING ERRCODE = '23514';
    END IF;

    RETURN NULL;
END;
$reversal$;

CREATE CONSTRAINT TRIGGER journal_reversal_must_be_exact
AFTER INSERT OR UPDATE ON journal_entries
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
WHEN (NEW.reversal_of_id IS NOT NULL)
EXECUTE FUNCTION app_private.assert_journal_reversal_valid();

COMMIT;
