-- Paddy App immutable stock movement ledger, migration 0003.
-- Apply after 0001_core_schema.sql and 0002_trader_ledger.sql.
BEGIN;

CREATE TABLE stock_movements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE RESTRICT,
    godown_id UUID NOT NULL,
    movement_type TEXT NOT NULL CHECK (
        movement_type IN (
            'purchase_receipt', 'sale_issue',
            'transfer_in', 'transfer_out',
            'adjustment_in', 'adjustment_out'
        )
    ),
    item_description TEXT NOT NULL CHECK (length(trim(item_description)) > 0),
    variety TEXT,
    quantity NUMERIC(20, 6) NOT NULL CHECK (quantity > 0),
    unit_id UUID NOT NULL,
    unit_factor_snapshot NUMERIC(24, 10)
        CHECK (unit_factor_snapshot IS NULL OR unit_factor_snapshot > 0),
    trade_document_line_id UUID,
    transfer_id UUID,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    notes TEXT,
    client_mutation_id UUID NOT NULL,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_stock_movements_workspace_id UNIQUE (workspace_id, id),
    CONSTRAINT uq_stock_movement_mutation UNIQUE (workspace_id, client_mutation_id),
    CONSTRAINT fk_stock_movement_godown_same_workspace
        FOREIGN KEY (workspace_id, godown_id)
        REFERENCES godowns(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_stock_movement_unit_same_workspace
        FOREIGN KEY (workspace_id, unit_id)
        REFERENCES unit_definitions(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT fk_stock_movement_trade_line_same_workspace
        FOREIGN KEY (workspace_id, trade_document_line_id)
        REFERENCES trade_document_lines(workspace_id, id) ON DELETE RESTRICT,
    CONSTRAINT ck_stock_movement_source
        CHECK (
            (movement_type IN ('purchase_receipt', 'sale_issue')
                AND trade_document_line_id IS NOT NULL AND transfer_id IS NULL)
            OR
            (movement_type IN ('transfer_in', 'transfer_out')
                AND trade_document_line_id IS NULL AND transfer_id IS NOT NULL)
            OR
            (movement_type IN ('adjustment_in', 'adjustment_out')
                AND trade_document_line_id IS NULL AND transfer_id IS NULL)
        )
);

CREATE INDEX ix_stock_movements_godown_time
    ON stock_movements(workspace_id, godown_id, occurred_at DESC);
CREATE INDEX ix_stock_movements_item
    ON stock_movements(workspace_id, item_description, variety);
CREATE INDEX ix_stock_movements_transfer
    ON stock_movements(workspace_id, transfer_id)
    WHERE transfer_id IS NOT NULL;
CREATE INDEX ix_stock_movements_document_line
    ON stock_movements(workspace_id, trade_document_line_id)
    WHERE trade_document_line_id IS NOT NULL;

CREATE FUNCTION app_private.validate_stock_movement()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $stock$
DECLARE
    v_document_type TEXT;
    v_document_status TEXT;
    v_document_godown UUID;
BEGIN
    IF NEW.trade_document_line_id IS NOT NULL THEN
        SELECT td.document_type, td.status, td.godown_id
          INTO v_document_type, v_document_status, v_document_godown
        FROM trade_document_lines tdl
        JOIN trade_documents td
          ON td.workspace_id = tdl.workspace_id
         AND td.id = tdl.document_id
        WHERE tdl.workspace_id = NEW.workspace_id
          AND tdl.id = NEW.trade_document_line_id;

        IF v_document_status IS DISTINCT FROM 'confirmed' THEN
            RAISE EXCEPTION 'Stock movements require a confirmed trade document'
                USING ERRCODE = '23514';
        END IF;

        IF (NEW.movement_type = 'purchase_receipt' AND v_document_type <> 'purchase')
           OR (NEW.movement_type = 'sale_issue' AND v_document_type <> 'sale') THEN
            RAISE EXCEPTION 'Stock movement type does not match purchase/sale document'
                USING ERRCODE = '23514';
        END IF;

        IF v_document_godown IS DISTINCT FROM NEW.godown_id THEN
            RAISE EXCEPTION 'Stock movement godown must match trade document godown'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END;
$stock$;

CREATE TRIGGER stock_movement_source_check
BEFORE INSERT OR UPDATE ON stock_movements
FOR EACH ROW EXECUTE FUNCTION app_private.validate_stock_movement();

CREATE FUNCTION app_private.reject_stock_movement_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $immutable$
BEGIN
    RAISE EXCEPTION 'Stock movements are immutable; correct them with compensating movements'
        USING ERRCODE = '55000';
END;
$immutable$;

CREATE TRIGGER stock_movements_are_immutable
BEFORE UPDATE OR DELETE ON stock_movements
FOR EACH ROW EXECUTE FUNCTION app_private.reject_stock_movement_mutation();

CREATE VIEW stock_on_hand WITH (security_invoker = true) AS
SELECT
    workspace_id,
    godown_id,
    item_description,
    variety,
    unit_id,
    SUM(
        CASE
            WHEN movement_type IN ('purchase_receipt', 'transfer_in', 'adjustment_in')
                THEN quantity
            ELSE -quantity
        END
    ) AS quantity_on_hand
FROM stock_movements
GROUP BY workspace_id, godown_id, item_description, variety, unit_id
HAVING SUM(
    CASE
        WHEN movement_type IN ('purchase_receipt', 'transfer_in', 'adjustment_in')
            THEN quantity
        ELSE -quantity
    END
) <> 0;

ALTER TABLE stock_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_movements FORCE ROW LEVEL SECURITY;

CREATE POLICY workspace_member_isolation ON stock_movements
USING (
    workspace_id = app_private.current_workspace_id()
    AND EXISTS (
        SELECT 1 FROM workspace_members wm
        WHERE wm.workspace_id = stock_movements.workspace_id
          AND wm.user_id = app_private.current_user_id()
          AND wm.status = 'active'
    )
)
WITH CHECK (
    workspace_id = app_private.current_workspace_id()
    AND EXISTS (
        SELECT 1 FROM workspace_members wm
        WHERE wm.workspace_id = stock_movements.workspace_id
          AND wm.user_id = app_private.current_user_id()
          AND wm.status = 'active'
    )
);

COMMIT;
