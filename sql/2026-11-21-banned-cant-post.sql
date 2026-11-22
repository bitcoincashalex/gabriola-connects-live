-- ============================================================================
-- Banned members can't add or change anything - Version 1.0.0 - 2026-11-21
-- Run in Supabase > SQL Editor (Strachan Family Project = Gabriola Connects).
-- Run BEFORE pushing v1.4.0 (the site works either way, but this is the part that holds).
-- Safe to run more than once.
--
-- Until now a ban was only checked by the site's screens (the forum page, the sign-in pop-up).
-- This adds a database rule on every table members write to: if your account is banned
-- (users.is_banned), you can't add or edit rows there - forum posts and replies, votes, reports,
-- images, events and RSVPs, Buy/Sell/Rent/Free listings and comments, volunteer listings,
-- private messages, alerts, directory entries. Everyone else is unaffected: these are
-- "restrictive" rules that only ever take away, they don't change who could already write.
-- Admin tools and the site's background jobs (service key) are not affected.
-- Undo: DROP POLICY "Banned members can't add" / "Banned members can't edit" on each table.
-- ============================================================================

BEGIN;

-- Is the signed-in member banned? (reads users without needing access to other members' rows)
CREATE OR REPLACE FUNCTION public.current_user_is_banned()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT coalesce((SELECT is_banned FROM public.users WHERE id = auth.uid()), false);
$$;
REVOKE ALL ON FUNCTION public.current_user_is_banned() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.current_user_is_banned() TO authenticated, anon;

DO $$
DECLARE
  t text;
  tables text[] := ARRAY[
    'bbs_posts', 'bbs_replies', 'bbs_post_images', 'bbs_reply_images',
    'bbs_post_votes', 'bbs_reply_votes', 'bbs_reports',
    'events', 'event_rsvps',
    'marketplace_listings', 'marketplace_comments',
    'volunteer_opportunities',
    'private_messages',
    'alerts',
    'directory_businesses'
  ];
  skipped text := '';
BEGIN
  FOREACH t IN ARRAY tables LOOP
    -- Only tables that exist and already have row security on (a restrictive rule does
    -- nothing on a table without it, and turning it on here could lock everyone out)
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
               WHERE n.nspname = 'public' AND c.relname = t AND c.relrowsecurity) THEN
      EXECUTE format('DROP POLICY IF EXISTS "Banned members can''t add" ON public.%I', t);
      EXECUTE format('CREATE POLICY "Banned members can''t add" ON public.%I AS RESTRICTIVE
                      FOR INSERT TO authenticated WITH CHECK (NOT public.current_user_is_banned())', t);
      EXECUTE format('DROP POLICY IF EXISTS "Banned members can''t edit" ON public.%I', t);
      EXECUTE format('CREATE POLICY "Banned members can''t edit" ON public.%I AS RESTRICTIVE
                      FOR UPDATE TO authenticated USING (NOT public.current_user_is_banned())
                      WITH CHECK (NOT public.current_user_is_banned())', t);
    ELSE
      skipped := skipped || t || ' ';
    END IF;
  END LOOP;
  IF skipped <> '' THEN
    RAISE NOTICE 'Not covered (table missing or row security off): %', skipped;
  END IF;
END $$;

COMMIT;

-- Check: one row per table, each with both rules. A table missing from this list wasn't covered.
SELECT tablename, count(*) AS rules
FROM pg_policies
WHERE schemaname = 'public' AND policyname IN ('Banned members can''t add', 'Banned members can''t edit')
GROUP BY tablename ORDER BY tablename;
