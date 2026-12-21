-- ==========================================================
-- RIDEWISE MASTER CHAT & CONTACTS SCHEMA SCRIPT
-- ==========================================================

-- 1. CONTACTS SYSTEM
create table if not exists public.contacts (
  user_id uuid references public.profiles(id) on delete cascade,
  contact_id uuid references public.profiles(id) on delete cascade,
  created_at timestamptz default now(),
  primary key (user_id, contact_id)
);

create index if not exists contacts_user_id_idx on public.contacts(user_id);

alter table public.contacts enable row level security;

drop policy if exists "Users can view their own contacts" on public.contacts;
create policy "Users can view their own contacts"
  on public.contacts for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Users can insert their own contacts" on public.contacts;
create policy "Users can insert their own contacts"
  on public.contacts for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users can remove their own contacts" on public.contacts;
create policy "Users can remove their own contacts"
  on public.contacts for delete
  to authenticated
  using (auth.uid() = user_id);

grant select, insert, delete on table public.contacts to authenticated;

create or replace function public.is_contact(target_user_id uuid)
returns boolean
language plpgsql
security definer
as $$
begin
  return exists (
    select 1 from public.contacts
    where user_id = auth.uid()
    and contact_id = target_user_id
  );
end;
$$;

grant execute on function public.is_contact(uuid) to authenticated;


-- 2. CHAT ROOMS, PARTICIPANTS & MESSAGES
create table if not exists public.chat_rooms (
  id uuid primary key default gen_random_uuid(),
  name text,
  is_group boolean default false,
  last_message_at timestamptz default now(),
  created_at timestamptz default now(),
  created_by uuid references public.profiles(id)
);

create table if not exists public.chat_participants (
  room_id uuid references public.chat_rooms(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  joined_at timestamptz default now(),
  primary key (room_id, user_id)
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid references public.chat_rooms(id) on delete cascade,
  sender_id uuid references public.profiles(id) on delete cascade,
  content text not null,
  message_type text default 'text' check (message_type in ('text', 'image', 'system', 'like')),
  is_read boolean default false,
  created_at timestamptz default now()
);

create index if not exists messages_room_id_idx on public.messages(room_id);
create index if not exists messages_created_at_idx on public.messages(created_at);
create index if not exists chat_participants_user_id_idx on public.chat_participants(user_id);

create or replace function public.update_room_last_message()
returns trigger
language plpgsql
security definer
as $$
begin
  update public.chat_rooms
  set last_message_at = now()
  where id = new.room_id;
  return new;
end;
$$;

drop trigger if exists trg_update_room_last_message on public.messages;
create trigger trg_update_room_last_message
  after insert on public.messages
  for each row
  execute function public.update_room_last_message();

alter table public.chat_rooms enable row level security;
alter table public.chat_participants enable row level security;
alter table public.messages enable row level security;

drop policy if exists "Participants can view their rooms" on public.chat_rooms;
create policy "Participants can view their rooms"
  on public.chat_rooms for select
  to authenticated
  using (
    exists (
      select 1 from public.chat_participants
      where room_id = public.chat_rooms.id
      and user_id = auth.uid()
    )
  );

drop policy if exists "Participants can view other participants in same room" on public.chat_participants;
create policy "Participants can view other participants in same room"
  on public.chat_participants for select
  to authenticated
  using (
    exists (
      select 1 from public.chat_participants as my_membership
      where my_membership.room_id = public.chat_participants.room_id
      and my_membership.user_id = auth.uid()
    )
  );

drop policy if exists "Users can insert their own participation" on public.chat_participants;
create policy "Users can insert their own participation"
  on public.chat_participants for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users can view messages in their rooms" on public.messages;
create policy "Users can view messages in their rooms"
  on public.messages for select
  to authenticated
  using (
    exists (
      select 1 from public.chat_participants
      where room_id = public.messages.room_id
      and user_id = auth.uid()
    )
  );

drop policy if exists "Users can send messages to their rooms" on public.messages;
create policy "Users can send messages to their rooms"
  on public.messages for insert
  to authenticated
  with check (
    auth.uid() = sender_id
    and exists (
      select 1 from public.chat_participants
      where room_id = public.messages.room_id
      and user_id = auth.uid()
    )
  );


-- 3. CHAT RPC FUNCTIONS (1-on-1 & Group Chats)
create or replace function public.get_or_create_1on1_chat(other_user_id uuid)
returns uuid
language plpgsql
security definer
as $$
declare
  v_room_id uuid;
  v_my_id uuid := auth.uid();
begin
  select p1.room_id into v_room_id
  from public.chat_participants p1
  join public.chat_participants p2 on p1.room_id = p2.room_id
  join public.chat_rooms r on p1.room_id = r.id
  where p1.user_id = v_my_id
    and p2.user_id = other_user_id
    and r.is_group = false
  limit 1;

  if v_room_id is null then
    insert into public.chat_rooms (is_group, created_by)
    values (false, v_my_id)
    returning id into v_room_id;

    insert into public.chat_participants (room_id, user_id)
    values (v_room_id, v_my_id), (v_room_id, other_user_id);
  end if;

  return v_room_id;
end;
$$;

create or replace function public.create_group_chat(
    group_name TEXT,
    participant_ids UUID[]
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_room_id UUID;
    v_my_id UUID := auth.uid();
    v_participant_id UUID;
begin
    IF v_my_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    INSERT INTO public.chat_rooms (name, is_group, created_by)
    VALUES (group_name, TRUE, v_my_id)
    RETURNING id INTO v_room_id;

    INSERT INTO public.chat_participants (room_id, user_id)
    VALUES (v_room_id, v_my_id);

    FOREACH v_participant_id IN ARRAY participant_ids
    LOOP
        IF v_participant_id != v_my_id THEN
            INSERT INTO public.chat_participants (room_id, user_id)
            VALUES (v_room_id, v_participant_id)
            ON CONFLICT DO NOTHING;
        END IF;
    END LOOP;

    RETURN v_room_id;
END;
$$;

grant select, insert, update on table public.chat_rooms to authenticated;
grant select, insert, delete on table public.chat_participants to authenticated;
grant select, insert, update on table public.messages to authenticated;

grant execute on function public.get_or_create_1on1_chat(uuid) to authenticated;
grant execute on function public.create_group_chat(TEXT, UUID[]) to authenticated;

-- 4. REALTIME PUBLICATION
begin;
  alter publication supabase_realtime drop table if exists public.chat_rooms;
  alter publication supabase_realtime drop table if exists public.messages;

  alter publication supabase_realtime add table public.chat_rooms;
  alter publication supabase_realtime add table public.messages;
commit;

-- 5. RELOAD SCHEMA CACHE
NOTIFY pgrst, 'reload schema';
