-- ==========================================================
-- RIDEWISE FITTER VERIFICATION & STORAGE RLS FIX
-- ==========================================================

-- 1. Grant table privileges for bicycle_fitter_profiles and professional_documents
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.bicycle_fitter_profiles TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.professional_documents TO authenticated;

-- 2. Enable RLS and policies on bicycle_fitter_profiles
ALTER TABLE public.bicycle_fitter_profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view fitter profiles" ON public.bicycle_fitter_profiles;
CREATE POLICY "Users can view fitter profiles"
ON public.bicycle_fitter_profiles FOR SELECT
TO authenticated
USING (true);

DROP POLICY IF EXISTS "Users can upsert own fitter profile" ON public.bicycle_fitter_profiles;
CREATE POLICY "Users can upsert own fitter profile"
ON public.bicycle_fitter_profiles FOR ALL
TO authenticated
USING (user_id = auth.uid())
WITH CHECK (user_id = auth.uid());

-- 3. Enable RLS and policies on professional_documents
ALTER TABLE public.professional_documents ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage own documents" ON public.professional_documents;
CREATE POLICY "Users can manage own documents"
ON public.professional_documents FOR ALL
TO authenticated
USING (user_id = auth.uid())
WITH CHECK (user_id = auth.uid());

-- 4. Setup Supabase Storage bucket ('fitter-documents') and RLS policies
INSERT INTO storage.buckets (id, name, public)
VALUES ('fitter-documents', 'fitter-documents', false)
ON CONFLICT (id) DO UPDATE SET public = false;

DROP POLICY IF EXISTS "Authenticated users can upload fitter documents" ON storage.objects;
CREATE POLICY "Authenticated users can upload fitter documents"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'fitter-documents' AND
  (storage.foldername(name))[1] = auth.uid()::text
);

DROP POLICY IF EXISTS "Users can view own fitter documents" ON storage.objects;
CREATE POLICY "Users can view own fitter documents"
ON storage.objects FOR SELECT
TO authenticated
USING (
  bucket_id = 'fitter-documents' AND
  (storage.foldername(name))[1] = auth.uid()::text
);

-- 5. Reload PostgREST schema cache
NOTIFY pgrst, 'reload schema';
