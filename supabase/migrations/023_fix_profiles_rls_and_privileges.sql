-- Grant table usage and privileges to authenticated users
grant usage on schema public to anon, authenticated;

grant select, insert, update on table public.profiles to authenticated;
grant select, insert, update on table public.user_roles to authenticated;
grant select, insert, update on table public.aspirant_profiles to authenticated;
grant select, insert, update on table public.cyclist_profiles to authenticated;
grant select, insert, update on table public.bicycle_fitter_profiles to authenticated;
grant select, insert, delete, update on table public.professional_documents to authenticated;

-- Enable RLS on profiles if not enabled
alter table public.profiles enable row level security;

-- Policy: Users can update their own profile
drop policy if exists "Users can update own profile" on public.profiles;
create policy "Users can update own profile"
on public.profiles for update
to authenticated
using (auth.uid() = id)
with check (auth.uid() = id);

-- Policy: Users can insert their own profile during registration
drop policy if exists "Users can insert own profile" on public.profiles;
create policy "Users can insert own profile"
on public.profiles for insert
to authenticated
with check (auth.uid() = id);

-- Notify schema reload
NOTIFY pgrst, 'reload schema';
