-- ============================================================================
-- Ferry winter schedule (Dec 1, 2026 to Mar 31, 2027) - Version 1.0.0 - 2026-12-01
-- Run in Supabase > SQL Editor (Strachan Family Project = Gabriola Connects).
-- RUN THIS BEFORE PUSHING v1.4.2. Safe to run more than once.
--
-- Checked on Dec 1 against BC Ferries' seasonal schedule (NAH-GAB and GAB-NAH) and ferrycam.ca.
--   1. Shown times now always match the real departure time. The last Gabriola sailing was
--      stored as 11:00 PM but shown as "11:05 PM"; BC Ferries says 11:00 PM.
--   2. Crossing is 25 minutes (BC Ferries' figure), so every arrival time moves 5 minutes later.
--   3. Christmas Day and New Year's Day (both Fridays) BC Ferries drops about half the Friday
--      sailings ("Except on Dec 25 & Jan 1"). New table ferry_schedule_skips lists sailings that
--      don't run on a given date, and ferry_runs_on() now checks it, so the ferry page, the
--      front page's next-ferry box and everything else that uses the schedule leave them out.
--      For future holidays, add rows to ferry_schedule_skips (see the bottom).
-- ============================================================================

BEGIN;

-- 1 and 2: displays from the real times, 25 minute crossing
UPDATE public.ferry_schedule
SET time_display      = to_char(departure_time, 'FMHH12:MI AM'),
    departure_display = to_char(departure_time, 'FMHH12:MI AM'),
    arrival_time      = departure_time + interval '25 minutes',
    arrival_display   = to_char(departure_time + interval '25 minutes', 'FMHH12:MI AM')
WHERE is_active;

-- 3: sailings that don't run on particular dates
CREATE TABLE IF NOT EXISTS public.ferry_schedule_skips (
  skip_date          date NOT NULL,
  departure_terminal text NOT NULL,          -- 'Gabriola' or 'Nanaimo', as in ferry_schedule
  departure_time     time NOT NULL,
  reason             text,
  PRIMARY KEY (skip_date, departure_terminal, departure_time)
);
ALTER TABLE public.ferry_schedule_skips ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can read ferry skips" ON public.ferry_schedule_skips;
CREATE POLICY "Anyone can read ferry skips" ON public.ferry_schedule_skips FOR SELECT USING (true);

CREATE OR REPLACE FUNCTION public.ferry_runs_on(fs ferry_schedule, d date)
 RETURNS boolean
 LANGUAGE sql
 STABLE
AS $function$
  SELECT CASE extract(isodow FROM d)::int
    WHEN 1 THEN fs.operates_monday
    WHEN 2 THEN fs.operates_tuesday
    WHEN 3 THEN fs.operates_wednesday
    WHEN 4 THEN fs.operates_thursday
    WHEN 5 THEN fs.operates_friday
    WHEN 6 THEN fs.operates_saturday
    WHEN 7 THEN fs.operates_sunday
  END
  AND NOT EXISTS (
    SELECT 1 FROM public.ferry_schedule_skips s
    WHERE s.skip_date = d
      AND s.departure_terminal = fs.departure_terminal
      AND s.departure_time = fs.departure_time
  )
$function$;

-- Dec 25, 2026 and Jan 1, 2027: the Friday sailings BC Ferries marks "Except on Dec 25 & Jan 1"
INSERT INTO public.ferry_schedule_skips (skip_date, departure_terminal, departure_time, reason)
SELECT d, t.terminal, t.dep::time, 'BC Ferries holiday schedule (Christmas / New Year''s Day)'
FROM unnest(ARRAY['2026-12-25'::date, '2027-01-01'::date]) AS d
CROSS JOIN (VALUES
  ('Gabriola','05:15'),('Gabriola','06:20'),('Gabriola','07:05'),('Gabriola','08:10'),
  ('Gabriola','09:20'),('Gabriola','10:35'),('Gabriola','11:50'),('Gabriola','13:45'),
  ('Gabriola','14:55'),('Gabriola','16:05'),('Gabriola','17:15'),
  ('Nanaimo','05:45'),('Nanaimo','06:55'),('Nanaimo','07:35'),('Nanaimo','08:45'),
  ('Nanaimo','09:55'),('Nanaimo','11:15'),('Nanaimo','13:10'),('Nanaimo','14:20'),
  ('Nanaimo','15:30'),('Nanaimo','16:40')
) AS t(terminal, dep)
ON CONFLICT DO NOTHING;

COMMIT;

-- Check 1: last Gabriola sailing should say 11:00 PM, arriving 11:25 PM
SELECT departure_terminal, departure_display, arrival_display
FROM public.ferry_schedule WHERE is_active AND departure_time >= '22:00' ORDER BY 1, departure_time;

-- Check 2: sailings on Christmas Day (should be 13 from Gabriola, 13 from Nanaimo)
SELECT fs.departure_terminal, count(*) AS sailings
FROM public.ferry_schedule fs
WHERE fs.is_active AND public.ferry_runs_on(fs, '2026-12-25')
GROUP BY 1 ORDER BY 1;

-- Another holiday later, e.g. Good Friday:
--   INSERT INTO public.ferry_schedule_skips (skip_date, departure_terminal, departure_time, reason)
--   VALUES ('2027-03-26', 'Gabriola', '05:15', 'Good Friday');
