-- ============================================================================
-- Welcome message: ask for the postal code - Version 1.0.0 - 2026-12-01
-- Run in Supabase > SQL Editor (Strachan Family Project = Gabriola Connects).
-- Safe to run more than once. Goes with v1.4.5 (the welcome email does the same).
--
-- New members who sign up with Google skip the form that asks for a postal code, and the email
-- form has it as optional, so many new members never enter one and there's no way to tell an
-- islander from a visitor. The welcome message in their site inbox now adds, only when they
-- have no postal code:
--   One more thing: please add your postal code to your profile, and tick "I am a Gabriola
--   Island Resident" if you live here. ... Your profile: https://www.gabriolaconnects.ca/profile/edit
-- Everything else in the message is unchanged (sql/2026-10-22-welcome-new-members.sql).
-- ============================================================================

CREATE OR REPLACE FUNCTION public.welcome_new_member()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  sender uuid := '713881fc-2506-490c-8d72-4c6205bd1093';  -- Gabriola Connects
  name   text;
  conv   uuid;
  msg    text;
BEGIN
  IF NEW.id = sender THEN
    RETURN NEW;
  END IF;

  name := COALESCE(NULLIF(trim(NEW.first_name), ''), NULLIF(split_part(trim(NEW.full_name), ' ', 1), ''));
  IF name IS NULL OR lower(name) = 'user' THEN
    name := NULL;
  END IF;

  msg := 'Welcome to Gabriola Connects' || COALESCE(', ' || name, '') || '. '
      || 'This is your first message on the site, and it lives here in your inbox. '
      || 'Members can message each other privately, and this is also where you''ll get a note when someone replies to your post or comments on your listing. '
      || E'\n\n'
      || 'Have a look around. The ferry status, events calendar, island alerts, forum, business directory, Island Map, volunteer listings and Buy, Sell, Rent & Free are all free to use, and I hope you find it useful. '
      || E'\n\n';

  IF NULLIF(trim(COALESCE(NEW.postal_code, '')), '') IS NULL THEN
    msg := msg
      || 'One more thing: please add your postal code to your profile, and tick "I am a Gabriola Island Resident" if you live here. '
      || 'It''s how the site tells islanders from visitors, and islanders get the Resident badge next to their name. Visitors are welcome too. '
      || 'Your profile: https://www.gabriolaconnects.ca/profile/edit'
      || E'\n\n';
  END IF;

  msg := msg
      || 'If something doesn''t work the way you expect, or you have an idea that would make it better, email connects@gabriolaconnects.ca and it comes straight to me.'
      || E'\n\n'
      || 'Alex';

  INSERT INTO public.message_conversations (participant_1, participant_2, last_message_at)
  VALUES (sender, NEW.id, now()) RETURNING id INTO conv;

  INSERT INTO public.private_messages (sender_id, receiver_id, message, conversation_id, read, link_url)
  VALUES (sender, NEW.id, msg, conv, false, 'https://www.gabriolaconnects.ca/');

  RETURN NEW;

EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'welcome message not sent: %', SQLERRM;   -- never blocks a registration
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.welcome_new_member() FROM PUBLIC, anon, authenticated;

-- Check: should say true (the function now mentions the postal code)
SELECT prosrc LIKE '%postal code to your profile%' AS updated
FROM pg_proc WHERE proname = 'welcome_new_member';
