-- Ensure complete_address and bike_fitting_specialty exist on public.profiles
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS complete_address TEXT;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS bike_fitting_specialty TEXT;
NOTIFY pgrst, 'reload schema';
