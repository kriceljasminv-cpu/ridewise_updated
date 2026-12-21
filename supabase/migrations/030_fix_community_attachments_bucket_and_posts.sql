-- Ensure community-attachments storage bucket exists and is public
INSERT INTO storage.buckets (id, name, public)
VALUES ('community-attachments', 'community-attachments', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "Authenticated users can upload community attachments" ON storage.objects;
CREATE POLICY "Authenticated users can upload community attachments"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'community-attachments' AND
  (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS "Anyone can view community attachments" ON storage.objects;
CREATE POLICY "Anyone can view community attachments"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'community-attachments');

NOTIFY pgrst, 'reload schema';
