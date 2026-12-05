ALTER TABLE public.week_published
  ADD COLUMN IF NOT EXISTS day_1_private text,
  ADD COLUMN IF NOT EXISTS day_2_private text,
  ADD COLUMN IF NOT EXISTS day_3_private text,
  ADD COLUMN IF NOT EXISTS day_4_private text,
  ADD COLUMN IF NOT EXISTS day_5_private text,
  ADD COLUMN IF NOT EXISTS day_6_private text,
  ADD COLUMN IF NOT EXISTS day_7_private text,
  ADD COLUMN IF NOT EXISTS habits_json jsonb;
