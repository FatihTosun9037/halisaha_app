create table if not exists public.profile_contacts (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  phone_number text not null check (
    char_length(regexp_replace(phone_number, '[^0-9]', '', 'g')) between 10 and 15
  ),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "Users can create their own profile" on public.profiles;
create policy "Users can create their own profile"
on public.profiles for insert to authenticated
with check (id = (select auth.uid()));

grant select, insert, update on public.profiles to authenticated;

alter table public.profile_contacts enable row level security;

drop policy if exists "Users can read their own contact" on public.profile_contacts;
create policy "Users can read their own contact"
on public.profile_contacts for select to authenticated
using (user_id = (select auth.uid()));

drop policy if exists "Users can insert their own contact" on public.profile_contacts;
create policy "Users can insert their own contact"
on public.profile_contacts for insert to authenticated
with check (user_id = (select auth.uid()));

drop policy if exists "Users can update their own contact" on public.profile_contacts;
create policy "Users can update their own contact"
on public.profile_contacts for update to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

grant select, insert, update on public.profile_contacts to authenticated;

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

  select count(*) into participant_count
  from public.match_participants
  where match_id = new.match_id;

  if participant_count >= match_data.max_players then
    raise exception 'Bu maçta boş yer kalmadı.';
  end if;

  return new;
end;
$$;

drop trigger if exists match_participants_guard_insert on public.match_participants;
create trigger match_participants_guard_insert
before insert on public.match_participants
for each row execute function public.guard_match_participant_insert();

create or replace function public.create_match(
  p_title text,
  p_starts_at timestamptz,
  p_location text,
  p_max_players smallint,
  p_needed_position text,
  p_fee_per_person text,
  p_latitude double precision,
  p_longitude double precision
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  created_match_id uuid;
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if not exists (
    select 1 from public.profile_contacts
    where user_id = caller_id
  ) then
    raise exception 'Maç oluşturmak için profilinize telefon numarası ekleyin.';
  end if;

  insert into public.matches (
    organizer_id, title, starts_at, location, max_players,
    needed_position, fee_per_person, latitude, longitude
  ) values (
    caller_id, p_title, p_starts_at, p_location, p_max_players,
    p_needed_position, p_fee_per_person, p_latitude, p_longitude
  ) returning id into created_match_id;

  insert into public.match_participants (match_id, user_id)
  values (created_match_id, caller_id);

  return created_match_id;
end;
$$;

revoke all on function public.create_match(text, timestamptz, text, smallint, text, text, double precision, double precision) from public, anon;
grant execute on function public.create_match(text, timestamptz, text, smallint, text, text, double precision, double precision) to authenticated;

create or replace function public.get_match_contacts(requested_match_id uuid)
returns table (id uuid, display_name text, phone_number text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not exists (
    select 1 from public.match_participants
    where match_id = requested_match_id
      and user_id = auth.uid()
  ) then
    raise exception 'Katılımcı iletişim bilgileri yalnızca maça katılanlara açıktır.';
  end if;

  return query
  select profiles.id, profiles.display_name, profile_contacts.phone_number
  from public.match_participants
  join public.profiles on profiles.id = match_participants.user_id
  left join public.profile_contacts on profile_contacts.user_id = profiles.id
  where match_participants.match_id = requested_match_id
  order by profiles.display_name;
end;
$$;

revoke all on function public.get_match_contacts(uuid) from public, anon;
grant execute on function public.get_match_contacts(uuid) to authenticated;

create table if not exists public.player_ratings (
  match_id uuid not null references public.matches (id) on delete cascade,
  rater_id uuid not null references public.profiles (id) on delete cascade,
  rated_user_id uuid not null references public.profiles (id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (match_id, rater_id, rated_user_id),
  check (rater_id <> rated_user_id)
);

create index if not exists player_ratings_rated_user_id_idx
on public.player_ratings (rated_user_id);

alter table public.player_ratings enable row level security;
revoke all on table public.player_ratings from public, anon, authenticated;

create or replace function public.list_rateable_matches(requested_player_id uuid)
returns table (
  match_id uuid,
  match_title text,
  starts_at timestamptz,
  existing_rating smallint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if requested_player_id = caller_id then
    return;
  end if;

  return query
  select m.id, m.title, m.starts_at, pr.rating
  from public.matches as m
  join public.match_participants as caller_participant
    on caller_participant.match_id = m.id
   and caller_participant.user_id = caller_id
  join public.match_participants as target_participant
    on target_participant.match_id = m.id
   and target_participant.user_id = requested_player_id
  left join public.player_ratings as pr
    on pr.match_id = m.id
   and pr.rater_id = caller_id
   and pr.rated_user_id = requested_player_id
  where m.starts_at <= now()
    and m.status <> 'cancelled'
  order by m.starts_at desc;
end;
$$;

revoke all on function public.list_rateable_matches(uuid) from public, anon;
grant execute on function public.list_rateable_matches(uuid) to authenticated;

create or replace function public.submit_player_rating(
  requested_match_id uuid,
  requested_player_id uuid,
  requested_rating smallint
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if requested_rating is null or requested_rating not between 1 and 5 then
    raise exception 'Puan 1 ile 5 arasında olmalıdır.';
  end if;

  if requested_player_id = caller_id then
    raise exception 'Kendinize puan veremezsiniz.';
  end if;

  if not exists (
    select 1
    from public.matches as m
    join public.match_participants as caller_participant
      on caller_participant.match_id = m.id
     and caller_participant.user_id = caller_id
    join public.match_participants as target_participant
      on target_participant.match_id = m.id
     and target_participant.user_id = requested_player_id
    where m.id = requested_match_id
      and m.starts_at <= now()
      and m.status <> 'cancelled'
  ) then
    raise exception 'Yalnızca birlikte katıldığınız geçmiş maçlardaki oyuncuları puanlayabilirsiniz.';
  end if;

  insert into public.player_ratings (
    match_id, rater_id, rated_user_id, rating
  ) values (
    requested_match_id, caller_id, requested_player_id, requested_rating
  )
  on conflict (match_id, rater_id, rated_user_id)
  do update set rating = excluded.rating, updated_at = now();

  update public.profiles
  set rating = coalesce((
    select avg(player_ratings.rating)
    from public.player_ratings
    where rated_user_id = requested_player_id
  ), 0)
  where id = requested_player_id;
end;
$$;

revoke all on function public.submit_player_rating(uuid, uuid, smallint) from public, anon;
grant execute on function public.submit_player_rating(uuid, uuid, smallint) to authenticated;

notify pgrst, 'reload';