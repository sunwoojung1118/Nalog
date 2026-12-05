ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS about_me text;

CREATE OR REPLACE FUNCTION public.update_about_me(p_about_me text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE profiles SET about_me = p_about_me WHERE id = auth.uid();
END;
$$;
