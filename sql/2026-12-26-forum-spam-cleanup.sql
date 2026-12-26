-- ============================================================================
-- Forum spam: admins can delete any post, and Spam / Fake hides everything the account posted
-- Version 1.0.0 - 2026-12-26
-- Run in Supabase > SQL Editor (Strachan Family Project = Gabriola Connects).
-- RUN THIS BEFORE PUSHING v1.4.7. Safe to run more than once.
--
-- 1. Rules that let a super admin or forum admin hide anyone's forum post or reply (the new Delete
--    button on every post page). If such a rule already exists, this adds a second one that says
--    the same thing, which does no harm.
-- 2. Marking a new member Spam / Fake (Admin > New users) now also hides every forum post and
--    reply that account made, anonymous ones included. They are hidden, not erased: they show in
--    Admin > Forum > Deleted posts and can be restored there. Undo lifts the ban but leaves the
--    posts hidden, so you choose what comes back.
-- ============================================================================

BEGIN;

-- 1. Forum admins can hide anyone's posts and replies
DROP POLICY IF EXISTS "Forum admins can edit any post" ON public.bbs_posts;
CREATE POLICY "Forum admins can edit any post" ON public.bbs_posts FOR UPDATE TO authenticated
  USING (EXISTS (SELECT 1 FROM public.users u WHERE u.id = auth.uid() AND (u.is_super_admin IS TRUE OR u.admin_forum IS TRUE)))
  WITH CHECK (EXISTS (SELECT 1 FROM public.users u WHERE u.id = auth.uid() AND (u.is_super_admin IS TRUE OR u.admin_forum IS TRUE)));

DROP POLICY IF EXISTS "Forum admins can edit any reply" ON public.bbs_replies;
CREATE POLICY "Forum admins can edit any reply" ON public.bbs_replies FOR UPDATE TO authenticated
  USING (EXISTS (SELECT 1 FROM public.users u WHERE u.id = auth.uid() AND (u.is_super_admin IS TRUE OR u.admin_forum IS TRUE)))
  WITH CHECK (EXISTS (SELECT 1 FROM public.users u WHERE u.id = auth.uid() AND (u.is_super_admin IS TRUE OR u.admin_forum IS TRUE)));

-- 2. Spam / Fake also hides the account's posts and replies
CREATE OR REPLACE FUNCTION public.set_resident_review(target_user uuid, choice text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  found_user boolean;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.users u WHERE u.id = auth.uid() AND u.is_super_admin IS TRUE) THEN
    RAISE EXCEPTION 'Only a super admin can review new members';
  END IF;
  IF choice NOT IN ('pending', 'resident', 'not_resident', 'spam') THEN
    RAISE EXCEPTION 'Unknown choice: %', choice;
  END IF;
  IF target_user = auth.uid() AND choice = 'spam' THEN
    RAISE EXCEPTION 'You can''t mark your own account as spam';
  END IF;

  UPDATE public.users SET
    resident_review = choice,
    is_resident = CASE choice WHEN 'resident' THEN true
                              WHEN 'pending' THEN is_resident
                              ELSE false END,
    can_post    = (choice <> 'spam'),
    can_comment = (choice <> 'spam'),
    is_banned   = CASE choice WHEN 'spam' THEN true
                              WHEN 'pending' THEN false   -- Undo lifts a spam ban
                              ELSE is_banned END
  WHERE id = target_user;
  found_user := FOUND;

  IF found_user AND choice = 'spam' THEN
    UPDATE public.bbs_posts SET is_active = false, deleted_at = now(), deleted_by = auth.uid()
    WHERE deleted_at IS NULL
      AND (user_id = target_user
           OR id IN (SELECT item_id FROM public.bbs_anonymous_authors WHERE item_type = 'post' AND user_id = target_user));

    UPDATE public.bbs_replies SET is_active = false, deleted_at = now(), deleted_by = auth.uid()
    WHERE deleted_at IS NULL
      AND (user_id = target_user
           OR id IN (SELECT item_id FROM public.bbs_anonymous_authors WHERE item_type = 'reply' AND user_id = target_user));
  END IF;

  RETURN found_user;
END;
$$;
REVOKE ALL ON FUNCTION public.set_resident_review(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_resident_review(uuid, text) TO authenticated;

COMMIT;

-- Check: should list both rules
SELECT tablename, policyname FROM pg_policies
WHERE policyname IN ('Forum admins can edit any post', 'Forum admins can edit any reply');
