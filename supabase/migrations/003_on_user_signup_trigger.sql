-- =============================================================================
-- SplitRight — On User Signup Trigger
-- Migration: 003_on_user_signup_trigger.sql
--
-- Fires after every INSERT on auth.users (i.e. after OTP verification).
-- Creates the public.users row and auto-links any user_contacts with
-- a matching phone number.
-- =============================================================================

CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Insert into public.users; ignore if the row already exists
    -- (duplicate webhook fires, retries, etc.)
    INSERT INTO public.users (id, phone_number, name, created_at, updated_at)
    VALUES (NEW.id, NEW.phone, '', now(), now())
    ON CONFLICT (id) DO NOTHING;

    -- Auto-link any contacts whose phone number matches this new user
    UPDATE public.user_contacts
    SET linked_user_id = NEW.id
    WHERE phone_number   = NEW.phone
      AND linked_user_id IS NULL;

    RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION handle_new_user();
