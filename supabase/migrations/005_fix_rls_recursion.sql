-- Fix infinite recursion in RLS policies for expenses / expense_shares.
--
-- Root cause:
--   expenses SELECT   → subquery on expense_shares (triggers expense_shares RLS)
--   expense_shares SELECT → subquery on expenses (triggers expenses RLS)
--   expense_shares SELECT → subquery on expense_shares itself (es2 inner query)
--
-- Fix: use SECURITY DEFINER helper functions that bypass RLS on the table
-- they query, breaking both mutual-recursion and self-recursion cycles.

-- ── Helper functions ──────────────────────────────────────────────────────────

-- Returns true if auth.uid() appears as user_id in any non-deleted share
-- for the given expense. Runs without RLS on expense_shares.
CREATE OR REPLACE FUNCTION auth_user_in_expense_shares(p_expense_id uuid)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM   expense_shares
        WHERE  expense_id = p_expense_id
          AND  user_id    = auth.uid()
          AND  deleted_at IS NULL
    );
$$;

-- Returns true if auth.uid() is the creator or payer of the given expense.
-- Runs without RLS on expenses.
CREATE OR REPLACE FUNCTION auth_user_is_expense_owner(p_expense_id uuid)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM   expenses
        WHERE  id                  = p_expense_id
          AND  deleted_at          IS NULL
          AND  (
              created_by_user_id = auth.uid()
              OR paid_by_user_id = auth.uid()
          )
    );
$$;

-- ── Recreate expenses SELECT policy ──────────────────────────────────────────

DROP POLICY IF EXISTS "expenses: select as participant" ON expenses;

CREATE POLICY "expenses: select as participant"
    ON expenses
    FOR SELECT
    USING (
        deleted_at IS NULL
        AND (
            created_by_user_id = auth.uid()
            OR paid_by_user_id = auth.uid()
            OR auth_user_in_expense_shares(id)   -- SECURITY DEFINER, no RLS cycle
        )
    );

-- ── Recreate expense_shares SELECT policy ────────────────────────────────────

DROP POLICY IF EXISTS "expense_shares: select as participant" ON expense_shares;

CREATE POLICY "expense_shares: select as participant"
    ON expense_shares
    FOR SELECT
    USING (
        deleted_at IS NULL
        AND (
            user_id = auth.uid()                              -- my own share
            OR auth_user_is_expense_owner(expense_id)         -- I created/paid the expense
            OR EXISTS (                                        -- share is for one of my contacts
                SELECT 1
                FROM   user_contacts uc
                WHERE  uc.id            = expense_shares.contact_id
                  AND  uc.owner_user_id = auth.uid()
            )
        )
    );
