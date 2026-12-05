-- Add new columns to profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS handle     text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS avatar_url text,
  ADD COLUMN IF NOT EXISTS aspires    text[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS streak     integer NOT NULL DEFAULT 0;

ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_handle_unique;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_handle_unique UNIQUE (handle);

-- RLS policies: profiles
DROP POLICY IF EXISTS "profiles_select" ON public.profiles;
DROP POLICY IF EXISTS "profiles_update" ON public.profiles;
CREATE POLICY "profiles_select" ON public.profiles FOR SELECT USING (true);
CREATE POLICY "profiles_update" ON public.profiles FOR UPDATE USING (auth.uid() = id);

-- RLS policies: follows
DROP POLICY IF EXISTS "follows_select" ON public.follows;
DROP POLICY IF EXISTS "follows_insert" ON public.follows;
DROP POLICY IF EXISTS "follows_delete" ON public.follows;
CREATE POLICY "follows_select" ON public.follows FOR SELECT USING (true);
CREATE POLICY "follows_insert" ON public.follows FOR INSERT WITH CHECK (auth.uid() = follower_id);
CREATE POLICY "follows_delete" ON public.follows FOR DELETE USING (auth.uid() = follower_id);

-- RLS policies: week_published
DROP POLICY IF EXISTS "week_select_own"       ON public.week_published;
DROP POLICY IF EXISTS "week_select_published" ON public.week_published;
DROP POLICY IF EXISTS "week_insert"           ON public.week_published;
DROP POLICY IF EXISTS "week_update"           ON public.week_published;
DROP POLICY IF EXISTS "week_delete"           ON public.week_published;
CREATE POLICY "week_select_own"       ON public.week_published FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "week_select_published" ON public.week_published FOR SELECT USING (published_at IS NOT NULL);
CREATE POLICY "week_insert"           ON public.week_published FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "week_update"           ON public.week_published FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "week_delete"           ON public.week_published FOR DELETE USING (auth.uid() = user_id);
