-- =============================================================================
-- SplitRight — Triggers and Row Level Security
-- Migration: 002_triggers_and_rls.sql
--
-- Contents:
--   1. updated_at auto-maintenance trigger (users, expenses)
--   2. user_pair_summaries upsert trigger (on ledger_entries INSERT)
--   3. RLS — enable on all 8 tables
--   4. RLS policies per table
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Section 1: updated_at maintenance
-- ---------------------------------------------------------------------------
-- Generic trigger function that sets updated_at = now() before any UPDATE.
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_expenses_updated_at
    BEFORE UPDATE ON expenses
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- ---------------------------------------------------------------------------
-- Section 2: user_pair_summaries — upsert trigger
-- ---------------------------------------------------------------------------
-- Fires AFTER INSERT on ledger_entries.
-- Only runs when BOTH from_user_id AND to_user_id are non-null (i.e. both
-- participants are registered users). Contact-only entries are skipped.
--
-- Canonical ordering convention:
--   user_a_id = LEAST(from_user_id, to_user_id)   (the smaller UUID)
--   user_b_id = GREATEST(from_user_id, to_user_id) (the larger UUID)
--   net_balance > 0  →  user_a owes user_b
--   net_balance < 0  →  user_b owes user_a (user_a is owed money)
--
-- On every expense_split / expense_reversal / settlement / write_off:
--   If NEW.from_user_id is user_a (the smaller id), then user_a is the debtor
--   → add amount to net_balance.
--   If NEW.from_user_id is user_b (the larger id), then user_b is the debtor
--   → subtract amount from net_balance.
CREATE OR REPLACE FUNCTION update_user_pair_summaries()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER  -- runs with definer privileges to bypass RLS on user_pair_summaries
AS $$
DECLARE
    v_user_a  uuid;
    v_user_b  uuid;
    v_delta   numeric(12,2);
BEGIN
    -- Only process entries between two registered users
    IF NEW.from_user_id IS NULL OR NEW.to_user_id IS NULL THEN
        RETURN NEW;
    END IF;

    -- Determine canonical ordering
    v_user_a := LEAST(NEW.from_user_id,    NEW.to_user_id);
    v_user_b := GREATEST(NEW.from_user_id, NEW.to_user_id);

    -- Compute the signed delta relative to user_a
    --   user_a is the debtor (from)  → net_balance increases  (+amount)
    --   user_a is the creditor (to)  → net_balance decreases  (-amount)
    IF NEW.from_user_id = v_user_a THEN
        v_delta :=  NEW.amount;
    ELSE
        v_delta := -NEW.amount;
    END IF;

    INSERT INTO user_pair_summaries (user_a_id, user_b_id, net_balance, last_activity_at)
    VALUES (v_user_a, v_user_b, v_delta, now())
    ON CONFLICT (user_a_id, user_b_id) DO UPDATE
        SET net_balance      = user_pair_summaries.net_balance + EXCLUDED.net_balance,
            last_activity_at = now();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_ledger_update_pair_summaries
    AFTER INSERT ON ledger_entries
    FOR EACH ROW EXECUTE FUNCTION update_user_pair_summaries();

-- =============================================================================
-- Section 3: Enable RLS on all tables
-- =============================================================================
ALTER TABLE users               ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_contacts       ENABLE ROW LEVEL SECURITY;
ALTER TABLE tags                ENABLE ROW LEVEL SECURITY;
ALTER TABLE expenses            ENABLE ROW LEVEL SECURITY;
ALTER TABLE expense_shares      ENABLE ROW LEVEL SECURITY;
ALTER TABLE ledger_entries      ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_pair_summaries ENABLE ROW LEVEL SECURITY;
ALTER TABLE push_tokens         ENABLE ROW LEVEL SECURITY;

-- =============================================================================
-- Section 4: RLS Policies
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 4a. users
-- ---------------------------------------------------------------------------
-- A user can read and update only their own row.
-- INSERT is handled exclusively by the on-user-signup Edge Function
-- (which runs as the service role and bypasses RLS).

CREATE POLICY "users: select own row"
    ON users
    FOR SELECT
    USING (id = auth.uid());

CREATE POLICY "users: update own row"
    ON users
    FOR UPDATE
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

-- ---------------------------------------------------------------------------
-- 4b. user_contacts
-- ---------------------------------------------------------------------------
-- Full CRUD for the owner of the contact.

CREATE POLICY "user_contacts: select own contacts"
    ON user_contacts
    FOR SELECT
    USING (owner_user_id = auth.uid());

CREATE POLICY "user_contacts: insert own contacts"
    ON user_contacts
    FOR INSERT
    WITH CHECK (owner_user_id = auth.uid());

CREATE POLICY "user_contacts: update own contacts"
    ON user_contacts
    FOR UPDATE
    USING (owner_user_id = auth.uid())
    WITH CHECK (owner_user_id = auth.uid());

CREATE POLICY "user_contacts: delete own contacts"
    ON user_contacts
    FOR DELETE
    USING (owner_user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 4c. expenses
-- ---------------------------------------------------------------------------
-- A user can read an expense if they are:
--   (a) the creator (created_by_user_id), or
--   (b) the payer (paid_by_user_id), or
--   (c) a participant in expense_shares (non-deleted share).
-- Only the creator can mutate the expense row; all mutations go through
-- Edge Functions (which run as service role), so client INSERT/UPDATE/DELETE
-- is blocked.

CREATE POLICY "expenses: select as participant"
    ON expenses
    FOR SELECT
    USING (
        deleted_at IS NULL
        AND (
            created_by_user_id = auth.uid()
            OR paid_by_user_id = auth.uid()
            OR EXISTS (
                SELECT 1
                FROM   expense_shares es
                WHERE  es.expense_id = expenses.id
                  AND  es.user_id    = auth.uid()
                  AND  es.deleted_at IS NULL
            )
        )
    );

-- INSERT / UPDATE / DELETE: blocked for direct client access.
-- Edge Functions use the service role key and bypass RLS entirely.
-- These explicit DENY-style policies make the intent clear.
-- (No policy = deny by default when RLS is enabled; these are omitted
--  intentionally — the absence of a permissive policy is the block.)

-- ---------------------------------------------------------------------------
-- 4d. tags
-- ---------------------------------------------------------------------------
-- SELECT: user can read a tag if the tag appears on any expense they
--         participate in (as creator, payer, or share holder).
-- INSERT: user can create tags where they are the creator.
-- UPDATE / DELETE: blocked — tags are managed via expense flow only.

CREATE POLICY "tags: select via expense participation"
    ON tags
    FOR SELECT
    USING (
        created_by_user_id = auth.uid()
        OR EXISTS (
            SELECT 1
            FROM   expenses e
            WHERE  e.tag_id     = tags.id
              AND  e.deleted_at IS NULL
              AND  (
                  e.created_by_user_id = auth.uid()
                  OR e.paid_by_user_id = auth.uid()
                  OR EXISTS (
                      SELECT 1
                      FROM   expense_shares es
                      WHERE  es.expense_id = e.id
                        AND  es.user_id    = auth.uid()
                        AND  es.deleted_at IS NULL
                  )
              )
        )
    );

CREATE POLICY "tags: insert own tags"
    ON tags
    FOR INSERT
    WITH CHECK (created_by_user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 4e. expense_shares
-- ---------------------------------------------------------------------------
-- SELECT: same participation rule as expenses (creator, payer, or share holder).
-- INSERT / UPDATE / DELETE: blocked for direct client access
--   (all mutations go through the create-expense / edit-expense Edge Functions).

CREATE POLICY "expense_shares: select as participant"
    ON expense_shares
    FOR SELECT
    USING (
        deleted_at IS NULL
        AND EXISTS (
            SELECT 1
            FROM   expenses e
            WHERE  e.id         = expense_shares.expense_id
              AND  e.deleted_at IS NULL
              AND  (
                  e.created_by_user_id = auth.uid()
                  OR e.paid_by_user_id = auth.uid()
                  OR EXISTS (
                      SELECT 1
                      FROM   expense_shares es2
                      WHERE  es2.expense_id = e.id
                        AND  es2.user_id    = auth.uid()
                        AND  es2.deleted_at IS NULL
                  )
              )
        )
    );

-- ---------------------------------------------------------------------------
-- 4f. ledger_entries
-- ---------------------------------------------------------------------------
-- SELECT: user can read entries where they are any of the four participant
--         columns. Contact-linked entries are also visible when the contact's
--         linked_user_id matches auth.uid() — resolved at query time.
-- INSERT / UPDATE / DELETE: blocked for direct client access (append-only;
--   all writes go through Edge Functions as service role).

CREATE POLICY "ledger_entries: select as participant"
    ON ledger_entries
    FOR SELECT
    USING (
        from_user_id = auth.uid()
        OR to_user_id = auth.uid()
        OR EXISTS (
            SELECT 1
            FROM   user_contacts uc
            WHERE  uc.id             = ledger_entries.from_contact_id
              AND  uc.linked_user_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1
            FROM   user_contacts uc
            WHERE  uc.id             = ledger_entries.to_contact_id
              AND  uc.linked_user_id = auth.uid()
        )
    );

-- ---------------------------------------------------------------------------
-- 4g. user_pair_summaries
-- ---------------------------------------------------------------------------
-- SELECT: user can read rows where they appear as user_a_id or user_b_id.
-- INSERT / UPDATE / DELETE: blocked for direct client access
--   (maintained exclusively by the update_user_pair_summaries trigger,
--    which runs as SECURITY DEFINER).

CREATE POLICY "user_pair_summaries: select own pairs"
    ON user_pair_summaries
    FOR SELECT
    USING (
        user_a_id = auth.uid()
        OR user_b_id = auth.uid()
    );

-- ---------------------------------------------------------------------------
-- 4h. push_tokens
-- ---------------------------------------------------------------------------
-- Full CRUD scoped to the token owner.

CREATE POLICY "push_tokens: select own tokens"
    ON push_tokens
    FOR SELECT
    USING (user_id = auth.uid());

CREATE POLICY "push_tokens: insert own tokens"
    ON push_tokens
    FOR INSERT
    WITH CHECK (user_id = auth.uid());

CREATE POLICY "push_tokens: update own tokens"
    ON push_tokens
    FOR UPDATE
    USING (user_id = auth.uid())
    WITH CHECK (user_id = auth.uid());

CREATE POLICY "push_tokens: delete own tokens"
    ON push_tokens
    FOR DELETE
    USING (user_id = auth.uid());
