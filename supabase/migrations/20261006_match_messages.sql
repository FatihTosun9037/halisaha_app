-- Mac odasi. Yalnizca organizator ve katilimcilar okur/yazar.
-- Supabase SQL editorunde bir kez calistirin.

create table public.match_messages (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null references public.matches (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  created_at timestamptz not null default now()
);

create index match_messages_match_created_idx
  on public.match_messages (match_id, created_at desc);

alter table public.match_messages replica identity full;

create function public.is_match_member(target_match uuid)
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select auth.uid() is not null
    and (
      exists (
        select 1
        from public.matches
        where matches.id = target_match
          and matches.organizer_id = auth.uid()
      )
      or exists (
        select 1
        from public.match_participants
        where match_participants.match_id = target_match
          and match_participants.user_id = auth.uid()
      )
    );
$$;

revoke all on function public.is_match_member(uuid) from public, anon;
grant execute on function public.is_match_member(uuid) to authenticated;

alter table public.match_messages enable row level security;

create policy "Match members can read messages"
on public.match_messages for select to authenticated
using (public.is_match_member(match_id));

create policy "Match members can send their own messages"
on public.match_messages for insert to authenticated
with check (
  sender_id = (select auth.uid())
  and public.is_match_member(match_id)
);

revoke all on table public.match_messages from public, anon;
grant select, insert on table public.match_messages to authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
    and not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'match_messages'
    )
  then
    alter publication supabase_realtime add table public.match_messages;
  end if;
end $$;
