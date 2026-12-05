ALTER TABLE public.week_published
  ADD COLUMN IF NOT EXISTS photos_json jsonb,
  ADD COLUMN IF NOT EXISTS tables_json jsonb;
