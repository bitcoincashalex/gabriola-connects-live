// components/DigestPrompt.tsx
// Asks each signed-in member once whether they want the weekly email update (Friday mornings).
// Version: 1.0.0
// Date: 2026-11-28
//
// The weekly email is opt-in: only members who tick it get it. Most members never opened their
// profile to find the checkbox, and people who sign up with Google skip the sign-up form, so this
// asks them on the site instead. "Yes please" turns it on; "No thanks" is remembered so we don't
// ask again (users.digest_asked_at, from sql/2026-11-28-digest-prompt.sql). The X just hides it
// for this visit and asks again next time.
// Not shown to members who already get it, banned members, or on the sign-in and profile pages.

'use client';

import { useEffect, useState } from 'react';
import { usePathname } from 'next/navigation';
import { Mail, X } from 'lucide-react';
import { supabase } from '@/lib/supabase';
import { useUser } from '@/components/AuthProvider';

const HIDE_KEY = 'digestPromptHidden';
const SKIP_PAGES = ['/signin', '/reset-password', '/profile/edit'];

export default function DigestPrompt() {
  const { user } = useUser();
  const pathname = usePathname() || '';
  const [show, setShow] = useState(false);
  const [saving, setSaving] = useState(false);
  const [done, setDone] = useState<'yes' | null>(null);

  useEffect(() => {
    let cancelled = false;
    setShow(false);
    if (!user || (user as any).is_banned) return;
    if (SKIP_PAGES.some(p => pathname.startsWith(p))) return;
    try { if (sessionStorage.getItem(HIDE_KEY)) return; } catch { /* private window: just ask */ }

    (async () => {
      const { data, error } = await supabase
        .from('users')
        .select('digest_email, digest_asked_at')
        .eq('id', user.id)
        .maybeSingle();
      if (cancelled || error || !data) return;   // column missing or can't read: stay quiet
      if (data.digest_email === true || data.digest_asked_at) return;
      setShow(true);
    })();

    return () => { cancelled = true; };
  }, [user, pathname]);

  const answer = async (yes: boolean) => {
    if (!user) return;
    setSaving(true);
    const { error } = await supabase
      .from('users')
      .update({ digest_email: yes, digest_asked_at: new Date().toISOString() })
      .eq('id', user.id);
    setSaving(false);
    if (error) {
      console.error('[digest prompt] could not save:', error.message);
      hideForNow();
      return;
    }
    if (yes) {
      setDone('yes');
      setTimeout(() => setShow(false), 3500);
    } else {
      setShow(false);
    }
  };

  const hideForNow = () => {
    try { sessionStorage.setItem(HIDE_KEY, '1'); } catch { /* ignore */ }
    setShow(false);
  };

  if (!show) return null;

  return (
    <div
      role="dialog"
      aria-labelledby="digest-prompt-title"
      className="fixed z-50 inset-x-3 bottom-24 lg:bottom-6 lg:left-auto lg:right-6 lg:w-[400px] bg-white border border-[#E3DCCF] rounded-2xl shadow-xl p-4"
    >
      {done === 'yes' ? (
        <p className="text-[15px] text-[#1F2A24] font-semibold flex items-center gap-2">
          <Mail className="w-5 h-5 text-gabriola-green flex-shrink-0" aria-hidden="true" />
          Done. Your first one comes Friday morning.
        </p>
      ) : (
        <>
          <div className="flex items-start gap-3">
            <div className="w-10 h-10 rounded-xl bg-[#E6EFE8] text-gabriola-green flex items-center justify-center flex-shrink-0">
              <Mail className="w-5 h-5" aria-hidden="true" />
            </div>
            <div className="flex-1 min-w-0">
              <h2 id="digest-prompt-title" className="font-bold text-[16px] text-gabriola-green-dark leading-tight">
                Want the weekly email update?
              </h2>
              <p className="text-[14px] text-[#5B6660] leading-snug mt-1">
                Every Friday morning: the week&apos;s events, Island News, new listings and forum topics, in one email. You can stop it any time.
              </p>
            </div>
            <button
              type="button"
              onClick={hideForNow}
              aria-label="Ask me later"
              className="p-1 -m-1 text-[#5B6660] hover:text-[#1F2A24]"
            >
              <X className="w-5 h-5" />
            </button>
          </div>
          <div className="flex gap-2 mt-3 pl-[52px]">
            <button
              type="button"
              disabled={saving}
              onClick={() => answer(true)}
              className="min-h-[44px] px-4 rounded-lg bg-gabriola-green text-white font-bold hover:bg-gabriola-green-dark disabled:opacity-60"
            >
              Yes please
            </button>
            <button
              type="button"
              disabled={saving}
              onClick={() => answer(false)}
              className="min-h-[44px] px-4 rounded-lg border border-[#CFC6B4] text-[#1F2A24] font-semibold hover:bg-gray-50 disabled:opacity-60"
            >
              No thanks
            </button>
          </div>
        </>
      )}
    </div>
  );
}
