-- Migration: 009_consistency_check_cron.sql
-- Schedules a nightly pg_cron job that calls the consistency-check edge function.
--
-- 1. The cron runs daily at 02:00 UTC. Results (issues found or "all clear") are
--    visible in the Supabase dashboard under Edge Function logs for consistency-check.
--
-- 2. Two project-level GUC settings must be configured before this job will work.
--    Run these once via the Supabase SQL editor (same pattern as 008_push_notification_trigger.sql):
--      ALTER DATABASE postgres SET app.settings.supabase_url = 'https://<project-ref>.supabase.co';
--      ALTER DATABASE postgres SET app.settings.cron_secret  = '<your-cron-secret>';
--    These are NOT committed to source control. The cron_secret must match the
--    CRON_SECRET edge function secret set in Supabase dashboard → Edge Functions → Secrets.
--
-- 3. Results are visible in Supabase edge function logs (dashboard → Edge Functions →
--    consistency-check → Logs). Each run logs either individual issue warnings or
--    "consistency-check: all clear".
--
-- 4. The function is read-only — it detects but does NOT fix data issues.
--    Any issues flagged require manual investigation and remediation.

-- ---------------------------------------------------------------------------
-- pg_cron extension (available on all Supabase projects)
-- ---------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS pg_cron SCHEMA extensions;

-- ---------------------------------------------------------------------------
-- Schedule: nightly at 02:00 UTC
-- ---------------------------------------------------------------------------
SELECT cron.schedule(
  'nightly-consistency-check',
  '0 2 * * *',
  $$
  SELECT net.http_post(
    url := current_setting('app.settings.supabase_url') || '/functions/v1/consistency-check',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'X-Cron-Secret', current_setting('app.settings.cron_secret')
    ),
    body := '{}'::jsonb
  ) AS request_id;
  $$
);
