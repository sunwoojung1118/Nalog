ALTER TABLE public.week_published
  ADD COLUMN IF NOT EXISTS blocks_json jsonb;
