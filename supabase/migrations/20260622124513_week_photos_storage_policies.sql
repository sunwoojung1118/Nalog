-- Note: the 'week-photos' bucket itself was created in the dashboard, not in a migration.
CREATE POLICY "week_photos_public_read" ON storage.objects
  FOR SELECT USING (bucket_id = 'week-photos');

CREATE POLICY "week_photos_auth_insert" ON storage.objects
  FOR INSERT WITH CHECK (
    bucket_id = 'week-photos'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "week_photos_auth_delete" ON storage.objects
  FOR DELETE USING (
    bucket_id = 'week-photos'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );
