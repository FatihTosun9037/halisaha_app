-- Mac mesaji yazilinca diger katilimcilara bildirim satiri acilir.
-- Supabase SQL editorunde bir kez calistirin.

create table public.chat_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  match_id uuid not null references public.matches (id) on delete cascade,
  message_id uuid not null references public.match_messages (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  sender_name text not null,
  match_title text not null,
  body text not null,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index chat_notifications_user_created_idx
  on public.chat_notifications (user_id, created_at desc);

create index chat_notifications_user_unread_idx
  on public.chat_notifications (user_id)
  where read_at is null;

alter table public.chat_notifications replica identity full;

create function public.notify_match_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  sender_label text;
  title text;
begin
  select profiles.display_name into sender_label
  from public.profiles
  where profiles.id = new.sender_id;

  select matches.title into title
  from public.matches
  where matches.id = new.match_id;

  insert into public.chat_notifications (
    user_id,
    match_id,
    message_id,
    sender_id,
    sender_name,
    match_title,
    body
  )
  select
    participants.user_id,
    new.match_id,
    new.id,
    new.sender_id,
    coalesce(sender_label, 'Oyuncu'),
    coalesce(title, 'Maç'),
    new.body
  from public.match_participants as participants
  where participants.match_id = new.match_id
    and participants.user_id is distinct from new.sender_id;

  return new;
end;
$$;

drop trigger if exists match_messages_notify on public.match_messages;
create trigger match_messages_notify
after insert on public.match_messages
for each row execute function public.notify_match_message();

revoke all on function public.notify_match_message() from public, anon, authenticated;

alter table public.chat_notifications enable row level security;

create policy "Users can read their chat notifications"
on public.chat_notifications for select to authenticated
using (user_id = (select auth.uid()));

create policy "Users can mark their chat notifications read"
on public.chat_notifications for update to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

create table public.device_tokens (
  token text primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  updated_at timestamptz not null default now()
);

alter table public.device_tokens enable row level security;

create policy "Users manage their own device token"
on public.device_tokens for all to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

revoke all on table public.device_tokens from public, anon;
grant select, insert, update, delete on table public.device_tokens to authenticated;

revoke all on table public.chat_notifications from public, anon;
grant select on table public.chat_notifications to authenticated;
grant update (read_at) on table public.chat_notifications to authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
    and not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'chat_notifications'
    )
  then
    alter publication supabase_realtime add table public.chat_notifications;
  end if;
end $$;
