-- Add settled_amount to expense_shares for FIFO settlement tracking.
-- Balance = SUM(share_amount - settled_amount) for active shares.
ALTER TABLE expense_shares
  ADD COLUMN settled_amount numeric(12,2) NOT NULL DEFAULT 0
  CONSTRAINT settled_amount_non_negative CHECK (settled_amount >= 0)
  CONSTRAINT settled_amount_le_share CHECK (settled_amount <= share_amount);
