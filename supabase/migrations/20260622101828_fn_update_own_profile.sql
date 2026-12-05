CREATE OR REPLACE FUNCTION public.update_own_profile(
  p_display_name text,
  p_handle       text,
  p_bio          text       DEFAULT NULL,
  p_aspires      text[]     DEFAULT '{}',
  p_avatar_url   text       DEFAULT NULL,
  p_banner_url   text       DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE profiles
  SET
    display_name = p_display_name,
    handle       = p_handle,
    bio          = p_bio,
    aspires      = p_aspires,
    avatar_url   = p_avatar_url,
    banner_url   = p_banner_url
  WHERE id = auth.uid();
END;
$$;
