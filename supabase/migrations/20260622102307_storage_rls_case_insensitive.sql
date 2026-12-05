DROP POLICY IF EXISTS "avatars_own_insert" ON storage.objects;
DROP POLICY IF EXISTS "avatars_own_update" ON storage.objects;
DROP POLICY IF EXISTS "banners_own_insert" ON storage.objects;
DROP POLICY IF EXISTS "banners_own_update" ON storage.objects;

CREATE POLICY "avatars_own_insert" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'avatars' AND auth.uid()::text = lower(split_part(name, '/', 1)));
CREATE POLICY "avatars_own_update" ON storage.objects FOR UPDATE TO authenticated
  USING      (bucket_id = 'avatars' AND auth.uid()::text = lower(split_part(name, '/', 1)));
CREATE POLICY "banners_own_insert" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'banners' AND auth.uid()::text = lower(split_part(name, '/', 1)));
CREATE POLICY "banners_own_update" ON storage.objects FOR UPDATE TO authenticated
  USING      (bucket_id = 'banners' AND auth.uid()::text = lower(split_part(name, '/', 1)));
