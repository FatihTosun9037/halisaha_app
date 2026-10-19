-- Supabase SQL Editor'da bir kez calistirin.
-- Eski create_match imzasi durur; mevcut uygulama mac acmaya devam eder.
-- Yeni kolonlar varsayilan deger alir.

alter table public.matches
  add column if not exists format text,
  add column if not exists audience text;

update public.matches set format = '5v5' where format is null;
update public.matches set audience = 'public' where audience is null;

alter table public.matches
  alter column format set default '5v5',
  alter column audience set default 'public',
  alter column format set not null,
  alter column audience set not null;

alter table public.matches drop constraint if exists matches_format_check;
alter table public.matches
  add constraint matches_format_check
  check (format in ('5v5', '6v6', '7v7', '8v8', '11v11'));

alter table public.matches drop constraint if exists matches_audience_check;
alter table public.matches
  add constraint matches_audience_check
  check (audience in ('public', 'circle'));

alter table public.fields
  add column if not exists hourly_fee text not null default 'Belirtilmedi',
  add column if not exists is_open boolean not null default true,
  add column if not exists latitude double precision,
  add column if not exists longitude double precision;

alter table public.profile_contacts
  add column if not exists visibility text;

update public.profile_contacts set visibility = 'match' where visibility is null;

alter table public.profile_contacts
  alter column visibility set default 'match',
  alter column visibility set not null;

alter table public.profile_contacts drop constraint if exists profile_contacts_visibility_check;
alter table public.profile_contacts
  add constraint profile_contacts_visibility_check
  check (visibility in ('hidden', 'organizer', 'match'));

create table if not exists public.match_invites (
  match_id uuid not null references public.matches (id) on delete cascade,
  phone_number text not null
    check (phone_number ~ '^[+][1-9][0-9]{9,14}$'),
  invited_by uuid not null references public.profiles (id) on delete cascade,
  invited_user_id uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (match_id, phone_number)
);

create table if not exists public.match_lineup (
  match_id uuid not null references public.matches (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  side text not null check (side in ('home', 'away')),
  x numeric not null check (x >= 0 and x <= 1),
  y numeric not null check (y >= 0 and y <= 1),
  primary key (match_id, user_id)
);

alter table public.match_invites enable row level security;
alter table public.match_lineup enable row level security;

drop policy if exists "Organizers can read their invites" on public.match_invites;
create policy "Organizers can read their invites"
on public.match_invites for select to authenticated
using (
  exists (
    select 1 from public.matches
    where matches.id = match_invites.match_id
      and matches.organizer_id = (select auth.uid())
  )
);

drop policy if exists "Match members can read lineup" on public.match_lineup;
create policy "Match members can read lineup"
on public.match_lineup for select to authenticated
using (public.is_match_member(match_id));

drop policy if exists "Organizers can insert lineup" on public.match_lineup;
create policy "Organizers can insert lineup"
on public.match_lineup for insert to authenticated
with check (
  exists (
    select 1 from public.matches
    where matches.id = match_lineup.match_id
      and matches.organizer_id = (select auth.uid())
  )
  and exists (
    select 1 from public.match_participants
    where match_participants.match_id = match_lineup.match_id
      and match_participants.user_id = match_lineup.user_id
  )
);

drop policy if exists "Organizers can update lineup" on public.match_lineup;
create policy "Organizers can update lineup"
on public.match_lineup for update to authenticated
using (
  exists (
    select 1 from public.matches
    where matches.id = match_lineup.match_id
      and matches.organizer_id = (select auth.uid())
  )
)
with check (
  exists (
    select 1 from public.matches
    where matches.id = match_lineup.match_id
      and matches.organizer_id = (select auth.uid())
  )
);

drop policy if exists "Organizers can delete lineup" on public.match_lineup;
create policy "Organizers can delete lineup"
on public.match_lineup for delete to authenticated
using (
  exists (
    select 1 from public.matches
    where matches.id = match_lineup.match_id
      and matches.organizer_id = (select auth.uid())
  )
);

revoke all on table public.match_invites from public, anon, authenticated;
grant select on table public.match_invites to authenticated;

revoke all on table public.match_lineup from public, anon, authenticated;
grant select, insert, update, delete on table public.match_lineup to authenticated;

-- Davet kontrolu security definer olmali. matches politikasi match_invites'a,
-- match_invites politikasi matches'a bakarsa Postgres listeyi "infinite recursion" ile reddeder.
create or replace function public.is_invited_to_match(target_match uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from public.match_invites
      where match_invites.match_id = target_match
        and match_invites.invited_user_id = (select auth.uid())
    );
$$;

revoke all on function public.is_invited_to_match(uuid) from public, anon;
grant execute on function public.is_invited_to_match(uuid) to authenticated;

drop policy if exists "Authenticated users can read matches" on public.matches;
create policy "Authenticated users can read matches"
on public.matches for select to authenticated
using (
  audience = 'public'
  or organizer_id = (select auth.uid())
  or exists (
    select 1 from public.match_participants
    where match_participants.match_id = matches.id
      and match_participants.user_id = (select auth.uid())
  )
  or public.is_invited_to_match(id)
);

create or replace function public.nearest_fields(
  p_latitude double precision,
  p_longitude double precision,
  p_limit integer default 8
)
returns table (
  id uuid,
  name text,
  location text,
  hourly_fee text,
  is_open boolean,
  latitude double precision,
  longitude double precision,
  distance_m double precision
)
language sql
stable
security invoker
set search_path = ''
as $$
  select
    fields.id,
    fields.name,
    fields.location,
    fields.hourly_fee,
    fields.is_open,
    fields.latitude,
    fields.longitude,
    6371000 * acos(least(1, greatest(-1,
      cos(radians(p_latitude)) * cos(radians(fields.latitude))
      * cos(radians(fields.longitude) - radians(p_longitude))
      + sin(radians(p_latitude)) * sin(radians(fields.latitude))
    ))) as distance_m
  from public.fields
  where fields.latitude is not null
    and fields.longitude is not null
    and fields.is_open
  order by distance_m
  limit least(greatest(coalesce(p_limit, 8), 1), 20);
$$;

revoke all on function public.nearest_fields(double precision, double precision, integer) from public, anon;
grant execute on function public.nearest_fields(double precision, double precision, integer) to authenticated;

create or replace function public.get_match_contacts(requested_match_id uuid)
returns table (id uuid, display_name text, phone_number text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  caller_is_organizer boolean;
begin
  if caller_id is null or not exists (
    select 1 from public.match_participants
    where match_id = requested_match_id
      and user_id = caller_id
  ) then
    raise exception 'Katılımcı iletişim bilgileri yalnızca maça katılanlara açıktır.';
  end if;

  select exists (
    select 1 from public.matches
    where matches.id = requested_match_id
      and matches.organizer_id = caller_id
  ) into caller_is_organizer;

  return query
  select
    profiles.id,
    profiles.display_name,
    case
      when profile_contacts.visibility = 'match' then profile_contacts.phone_number
      when profile_contacts.visibility = 'organizer' and caller_is_organizer
        then profile_contacts.phone_number
      else null
    end
  from public.match_participants
  join public.profiles on profiles.id = match_participants.user_id
  left join public.profile_contacts on profile_contacts.user_id = profiles.id
  where match_participants.match_id = requested_match_id
  order by profiles.display_name;
end;
$$;

create or replace function public.invite_player_by_phone(
  p_match_id uuid,
  p_phone_number text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  matched_user uuid;
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if not exists (
    select 1 from public.matches
    where id = p_match_id
      and organizer_id = caller_id
  ) then
    raise exception 'Yalnızca etkinliğin organizatörü davet edebilir.';
  end if;

  if p_phone_number is null or p_phone_number !~ '^[+][1-9][0-9]{9,14}$' then
    raise exception 'Telefon numarası +90 ile başlayan geçerli bir numara olmalıdır.';
  end if;

  select user_id into matched_user
  from public.profile_contacts
  where phone_number = p_phone_number;

  insert into public.match_invites (
    match_id, phone_number, invited_by, invited_user_id
  ) values (
    p_match_id, p_phone_number, caller_id, matched_user
  )
  on conflict (match_id, phone_number) do update
    set invited_user_id = excluded.invited_user_id;
end;
$$;

revoke all on function public.invite_player_by_phone(uuid, text) from public, anon;
grant execute on function public.invite_player_by_phone(uuid, text) to authenticated;

create or replace function public.guard_match_participant_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  match_data public.matches%rowtype;
  participant_count integer;
begin
  if auth.uid() is null or new.user_id <> auth.uid() then
    raise exception 'Yalnızca kendi hesabınızla maça katılabilirsiniz.';
  end if;

  select * into match_data
  from public.matches
  where id = new.match_id
  for update;

  if not found then
    raise exception 'Maç bulunamadı.';
  end if;

  if match_data.status <> 'open' or match_data.starts_at <= now() then
    raise exception 'Bu maç katılıma açık değil.';
  end if;

  if not exists (
    select 1 from public.profile_contacts
    where user_id = new.user_id
  ) then
    raise exception 'Maça katılmak için profilinize telefon numarası ekleyin.';
  end if;

  if match_data.audience = 'circle'
     and match_data.organizer_id is distinct from new.user_id
     and not exists (
       select 1 from public.match_invites
       where match_id = new.match_id
         and invited_user_id = new.user_id
     ) then
    raise exception 'Bu etkinliğe yalnızca davetliler katılabilir.';
  end if;

  select count(*) into participant_count
  from public.match_participants
  where match_id = new.match_id;

  if participant_count >= match_data.max_players then
    raise exception 'Bu maçta boş yer kalmadı.';
  end if;

  return new;
end;
$$;

-- Eski 8 parametreli create_match durur. Yeni uygulama kadro ve etkinlik tipi yollar.
create or replace function public.create_match(
  p_title text,
  p_starts_at timestamptz,
  p_location text,
  p_max_players smallint,
  p_needed_position text,
  p_fee_per_person text,
  p_latitude double precision,
  p_longitude double precision,
  p_format text,
  p_audience text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  created_match_id uuid;
  capacity smallint;
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if p_format not in ('5v5', '6v6', '7v7', '8v8', '11v11') then
    raise exception 'Kadro biçimi geçersiz.';
  end if;

  if p_audience not in ('public', 'circle') then
    raise exception 'Etkinlik tipi geçersiz.';
  end if;

  if not exists (
    select 1 from public.profile_contacts
    where user_id = caller_id
  ) then
    raise exception 'Maç oluşturmak için profilinize telefon numarası ekleyin.';
  end if;

  capacity := case p_format
    when '5v5' then 10
    when '6v6' then 12
    when '7v7' then 14
    when '8v8' then 16
    else 22
  end;

  insert into public.matches (
    organizer_id, title, starts_at, location, max_players,
    format, audience, needed_position, fee_per_person, latitude, longitude
  ) values (
    caller_id, p_title, p_starts_at, p_location, capacity,
    p_format, p_audience, p_needed_position, p_fee_per_person,
    p_latitude, p_longitude
  ) returning id into created_match_id;

  insert into public.match_participants (match_id, user_id)
  values (created_match_id, caller_id);

  return created_match_id;
end;
$$;

revoke all on function public.create_match(text, timestamptz, text, smallint, text, text, double precision, double precision, text, text) from public, anon;
grant execute on function public.create_match(text, timestamptz, text, smallint, text, text, double precision, double precision, text, text) to authenticated;

notify pgrst, 'reload';
