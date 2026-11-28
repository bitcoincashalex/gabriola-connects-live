-- ============================================================================
-- Weekly email: ask members once - Version 1.0.0 - 2026-11-28
-- Run in Supabase > SQL Editor (Strachan Family Project = Gabriola Connects).
-- RUN THIS BEFORE PUSHING v1.4.1. Safe to run more than once.
--
-- Adds users.digest_asked_at: when a member answered "Want the weekly email update?"
-- (components/DigestPrompt.tsx) or saved their profile's notification settings. Members who
-- already get the weekly email, or who have answered, aren't asked again.
-- Members can already update their own row, and this column isn't one of the locked admin
-- fields, so no rule changes are needed.
-- ============================================================================

ALTER TABLE public.users ADD COLUMN IF NOT EXISTS digest_asked_at timestamptz;

-- Check: how many will be asked (everyone not already getting it)
SELECT count(*) FILTER (WHERE digest_email)                                 AS getting_it,
       count(*) FILTER (WHERE NOT digest_email AND digest_asked_at IS NULL) AS will_be_asked,
       count(*)                                                             AS members
FROM public.users;
