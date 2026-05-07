-- Migration: 008_push_notification_trigger.sql
-- Creates the push_tokens table and a DB trigger that fires a push notification
-- via the notify-ledger-entry edge function whenever a new ledger_entry is inserted.
--
-- Prerequisites (set once per Supabase project, not in this migration):
--   ALTER DATABASE postgres SET app.settings.supabase_url = 'https://<project-ref>.supabase.co';
--   ALTER DATABASE postgres SET app.settings.trigger_secret = '<your-secret>';
-- These are stored as Postgres GUC settings and are NOT committed to source control.
-- Set them in the Supabase dashboard → Project Settings → Database → Connection strings,
-- or run the ALTER DATABASE statements via the SQL editor after deployment.

-- push_tokens table and RLS policies already exist from 001_initial_schema.sql
-- and 002_triggers_and_rls.sql. This migration only adds the trigger.

-- ---------------------------------------------------------------------------
-- pg_net extension (used for async HTTP calls from triggers)
-- ---------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS pg_net SCHEMA extensions;

-- ---------------------------------------------------------------------------
-- Trigger function: notify_on_ledger_entry
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION notify_on_ledger_entry()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  expense_title text;
  payload jsonb;
  supabase_url text;
  trigger_secret text;
BEGIN
  -- Only notify for expense_split entries to registered users
  IF NEW.entry_type != 'expense_split' OR NEW.to_user_id IS NULL THEN
    RETURN NEW;
  END IF;

  -- Fetch expense title if available
  IF NEW.expense_id IS NOT NULL THEN
    SELECT title INTO expense_title FROM expenses WHERE id = NEW.expense_id;
  END IF;

  -- Read project-level GUC settings (set via ALTER DATABASE, not in this migration)
  supabase_url    := current_setting('app.settings.supabase_url', true);
  trigger_secret  := current_setting('app.settings.trigger_secret', true);

  -- Bail out gracefully if settings are not configured yet
  IF supabase_url IS NULL OR supabase_url = '' THEN
    RETURN NEW;
  END IF;

  payload := jsonb_build_object(
    'id',                 NEW.id,
    'from_user_id',       NEW.from_user_id,
    'from_contact_id',    NEW.from_contact_id,
    'to_user_id',         NEW.to_user_id,
    'to_contact_id',      NEW.to_contact_id,
    'amount',             NEW.amount,
    'currency',           NEW.currency,
    'entry_type',         NEW.entry_type,
    'expense_id',         NEW.expense_id,
    'created_by_user_id', NEW.created_by_user_id,
    'note',               NEW.note,
    'expense_title',      expense_title
  );

  PERFORM extensions.http_post(
    url     := supabase_url || '/functions/v1/notify-ledger-entry',
    headers := jsonb_build_object(
      'Content-Type',    'application/json',
      'X-Trigger-Secret', trigger_secret
    ),
    body    := payload
  );

  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- Attach trigger to ledger_entries
-- ---------------------------------------------------------------------------
DROP TRIGGER IF EXISTS on_ledger_entry_insert ON ledger_entries;

CREATE TRIGGER on_ledger_entry_insert
  AFTER INSERT ON ledger_entries
  FOR EACH ROW EXECUTE FUNCTION notify_on_ledger_entry();
