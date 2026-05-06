-- =============================================================================
-- SplitRight — Initial Schema
-- Migration: 001_initial_schema.sql
--
-- Tables (in dependency order):
--   1. users
--   2. user_contacts
--   3. tags
--   4. expenses
--   5. expense_shares
--   6. ledger_entries
--   7. user_pair_summaries
--   8. push_tokens
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Extensions
-- ---------------------------------------------------------------------------
-- gen_random_uuid() is available natively in Postgres 13+. pgcrypto is kept
-- as a belt-and-suspenders fallback for older Supabase project versions.
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------------------
-- Section 1: users
-- ---------------------------------------------------------------------------
-- Registered, phone-verified accounts only.
-- Rows are created by the on-user-signup Edge Function (not directly by clients).
CREATE TABLE users (
    id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
    phone_number  text        NOT NULL UNIQUE,   -- E.164 format, e.g. +91XXXXXXXXXX
    name          text        NOT NULL,
    avatar_url    text,                           -- nullable
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- Section 2: user_contacts
-- ---------------------------------------------------------------------------
-- Every person a user interacts with — registered or not.
-- When display_name is null AND linked_user_id is null the owner must be
-- prompted to fill in a name; this is an allowed intermediate state.
CREATE TABLE user_contacts (
    id              uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_user_id   uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    linked_user_id  uuid        REFERENCES users (id) ON DELETE SET NULL,  -- set when contact joins SplitRight
    display_name    text,                    -- nullable; used only when not linked to a registered user
    phone_number    text,                    -- nullable; unverified claim, stored in E.164 format
    created_at      timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- Section 3: tags
-- ---------------------------------------------------------------------------
-- Ephemeral labels for organising expenses. No accounting state.
CREATE TABLE tags (
    id                  uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
    name                text        NOT NULL,
    created_by_user_id  uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    created_at          timestamptz NOT NULL DEFAULT now(),

    -- Tag names are case-insensitively unique per creator
    CONSTRAINT tags_name_creator_unique UNIQUE (created_by_user_id, name)
);

-- The UNIQUE above is on the raw name; the spec requires case-insensitive
-- uniqueness. We enforce it with a unique index on LOWER(name) instead
-- (the table-level UNIQUE constraint above is dropped and replaced below).
ALTER TABLE tags DROP CONSTRAINT tags_name_creator_unique;

CREATE UNIQUE INDEX tags_lower_name_creator_unique
    ON tags (created_by_user_id, LOWER(name));

-- ---------------------------------------------------------------------------
-- Section 4: expenses
-- ---------------------------------------------------------------------------
-- Human-readable record of what happened.
-- paid_by_user_id is always a registered user (the one who fronted the money).
-- Soft-delete via deleted_at; hard deletes are not allowed.
CREATE TABLE expenses (
    id                  uuid          PRIMARY KEY DEFAULT gen_random_uuid(),
    paid_by_user_id     uuid          NOT NULL REFERENCES users (id),
    title               text          NOT NULL,
    total_amount        numeric(12,2) NOT NULL CHECK (total_amount > 0),
    currency            char(3)       NOT NULL DEFAULT 'INR',
    split_type          text          NOT NULL
                            CHECK (split_type IN ('equal', 'percentage', 'amount')),
    tag_id              uuid          REFERENCES tags (id) ON DELETE SET NULL,  -- nullable; one tag per expense
    expense_date        date          NOT NULL,
    receipt_url         text,         -- nullable; signed URL into private Storage bucket
    notes               text,         -- nullable
    created_by_user_id  uuid          NOT NULL REFERENCES users (id),
    created_at          timestamptz   NOT NULL DEFAULT now(),
    updated_at          timestamptz   NOT NULL DEFAULT now(),
    deleted_at          timestamptz             -- nullable; soft delete only
);

-- ---------------------------------------------------------------------------
-- Section 5: expense_shares
-- ---------------------------------------------------------------------------
-- The split breakdown — who owes what within a specific expense.
-- Includes the payer's own share (even though no ledger entry is created for it).
-- Exactly one of user_id / contact_id must be non-null.
CREATE TABLE expense_shares (
    id                  uuid          PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_id          uuid          NOT NULL REFERENCES expenses (id) ON DELETE CASCADE,
    user_id             uuid          REFERENCES users (id) ON DELETE SET NULL,
    contact_id          uuid          REFERENCES user_contacts (id) ON DELETE SET NULL,
    share_amount        numeric(12,2) NOT NULL CHECK (share_amount >= 0),
    share_percentage    numeric(5,2),   -- nullable; populated for percentage splits, display only
    created_at          timestamptz   NOT NULL DEFAULT now(),
    deleted_at          timestamptz,    -- nullable; soft delete for edits

    CONSTRAINT expense_shares_participant_check
        CHECK (
            (user_id IS NOT NULL AND contact_id IS NULL) OR
            (user_id IS NULL     AND contact_id IS NOT NULL)
        )
);

-- ---------------------------------------------------------------------------
-- Section 6: ledger_entries
-- ---------------------------------------------------------------------------
-- The financial record — every debt created and every settlement made.
-- APPEND-ONLY: rows are never updated or deleted.
--
-- from_* = debtor,  to_* = creditor
-- Exactly one of (from_user_id, from_contact_id) must be non-null.
-- Exactly one of (to_user_id,   to_contact_id)   must be non-null.
CREATE TABLE ledger_entries (
    id                  uuid          PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Debtor (who owes money)
    from_user_id        uuid          REFERENCES users (id),
    from_contact_id     uuid          REFERENCES user_contacts (id),

    -- Creditor (who is owed money)
    to_user_id          uuid          REFERENCES users (id),
    to_contact_id       uuid          REFERENCES user_contacts (id),

    amount              numeric(12,2) NOT NULL CHECK (amount > 0),
    currency            char(3)       NOT NULL DEFAULT 'INR',
    entry_type          text          NOT NULL
                            CHECK (entry_type IN (
                                'expense_split',
                                'expense_reversal',
                                'settlement',
                                'write_off'
                            )),
    expense_id          uuid          REFERENCES expenses (id),        -- null for settlements / write-offs
    expense_share_id    uuid          REFERENCES expense_shares (id),  -- null for settlements / write-offs
    recorded_at         timestamptz   NOT NULL DEFAULT now(),
    created_by_user_id  uuid          NOT NULL REFERENCES users (id),
    note                text,         -- nullable; e.g. "UPI payment"

    -- Exactly one debtor identity
    CONSTRAINT ledger_from_participant_check
        CHECK (
            (from_user_id IS NOT NULL AND from_contact_id IS NULL) OR
            (from_user_id IS NULL     AND from_contact_id IS NOT NULL)
        ),

    -- Exactly one creditor identity
    CONSTRAINT ledger_to_participant_check
        CHECK (
            (to_user_id IS NOT NULL AND to_contact_id IS NULL) OR
            (to_user_id IS NULL     AND to_contact_id IS NOT NULL)
        )

    -- Note: from_* and to_* must not resolve to the same person.
    -- This is enforced at the Edge Function layer because resolving
    -- contact → linked_user_id cannot be expressed in a simple CHECK.
);

-- ---------------------------------------------------------------------------
-- Section 7: user_pair_summaries
-- ---------------------------------------------------------------------------
-- Denormalised home-screen data. Updated by a Postgres trigger on every
-- ledger_entries INSERT. Only covers registered user pairs.
--
-- Convention:
--   user_a_id < user_b_id  (canonical UUID ordering — enforced by CHECK)
--   net_balance > 0  →  user_a owes user_b
--   net_balance < 0  →  user_b owes user_a
--   net_balance = 0  →  settled
CREATE TABLE user_pair_summaries (
    user_a_id               uuid          NOT NULL REFERENCES users (id),
    user_b_id               uuid          NOT NULL REFERENCES users (id),
    net_balance             numeric(12,2) NOT NULL DEFAULT 0,
    oldest_unsettled_date   date,         -- nullable; date of first unpaid expense between this pair
    last_activity_at        timestamptz,  -- nullable; updated on every ledger change

    PRIMARY KEY (user_a_id, user_b_id),

    -- Enforce canonical ordering so there is exactly one row per pair
    CONSTRAINT user_pair_summaries_canonical_order
        CHECK (user_a_id < user_b_id)
);

-- ---------------------------------------------------------------------------
-- Section 8: push_tokens
-- ---------------------------------------------------------------------------
CREATE TABLE push_tokens (
    id          uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    token       text        NOT NULL,
    platform    text        NOT NULL CHECK (platform IN ('ios', 'android')),
    created_at  timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT push_tokens_user_token_unique UNIQUE (user_id, token)
);

-- =============================================================================
-- Indexes
-- =============================================================================

-- ---------------------------------------------------------------------------
-- users
-- ---------------------------------------------------------------------------
-- phone_number already has a UNIQUE index from the column constraint.

-- ---------------------------------------------------------------------------
-- user_contacts
-- ---------------------------------------------------------------------------
CREATE INDEX idx_contacts_owner
    ON user_contacts (owner_user_id);

-- Contact lookup by phone — used by on-user-signup to auto-link contacts
CREATE INDEX idx_contacts_phone
    ON user_contacts (phone_number)
    WHERE phone_number IS NOT NULL;

-- Contact lookup by the linked registered user
CREATE INDEX idx_contacts_linked
    ON user_contacts (linked_user_id)
    WHERE linked_user_id IS NOT NULL;

-- ---------------------------------------------------------------------------
-- tags
-- ---------------------------------------------------------------------------
CREATE INDEX idx_tags_creator
    ON tags (created_by_user_id);

-- ---------------------------------------------------------------------------
-- expenses
-- ---------------------------------------------------------------------------
-- Most recent expenses first per creator
CREATE INDEX idx_expenses_created_by_date
    ON expenses (created_by_user_id, expense_date DESC)
    WHERE deleted_at IS NULL;

-- Most recent expenses first per payer
CREATE INDEX idx_expenses_paid_by_date
    ON expenses (paid_by_user_id, expense_date DESC)
    WHERE deleted_at IS NULL;

-- Tag-based expense lookup (for settlement suggestion)
CREATE INDEX idx_expenses_tag
    ON expenses (tag_id)
    WHERE deleted_at IS NULL;

-- ---------------------------------------------------------------------------
-- expense_shares
-- ---------------------------------------------------------------------------
CREATE INDEX idx_shares_expense
    ON expense_shares (expense_id)
    WHERE deleted_at IS NULL;

CREATE INDEX idx_shares_user
    ON expense_shares (user_id)
    WHERE deleted_at IS NULL;

CREATE INDEX idx_shares_contact
    ON expense_shares (contact_id)
    WHERE deleted_at IS NULL;

-- ---------------------------------------------------------------------------
-- ledger_entries
-- ---------------------------------------------------------------------------
-- Balance computation queries filter by from_user_id or to_user_id with
-- chronological ordering
CREATE INDEX idx_ledger_from_user
    ON ledger_entries (from_user_id, recorded_at DESC);

CREATE INDEX idx_ledger_to_user
    ON ledger_entries (to_user_id, recorded_at DESC);

CREATE INDEX idx_ledger_from_contact
    ON ledger_entries (from_contact_id, recorded_at DESC);

CREATE INDEX idx_ledger_to_contact
    ON ledger_entries (to_contact_id, recorded_at DESC);

-- Expense-level drill-down (all entries for a specific expense)
CREATE INDEX idx_ledger_expense
    ON ledger_entries (expense_id)
    WHERE expense_id IS NOT NULL;

-- ---------------------------------------------------------------------------
-- user_pair_summaries
-- ---------------------------------------------------------------------------
-- Home screen: fetch all pairs for a given user and sort by net_balance
CREATE INDEX idx_pair_summaries_a
    ON user_pair_summaries (user_a_id, net_balance);

CREATE INDEX idx_pair_summaries_b
    ON user_pair_summaries (user_b_id, net_balance);

-- ---------------------------------------------------------------------------
-- push_tokens
-- ---------------------------------------------------------------------------
CREATE INDEX idx_push_tokens_user
    ON push_tokens (user_id);
