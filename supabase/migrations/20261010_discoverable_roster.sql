-- Oyuncu aramada görünmeyi kendisi açar.
-- Organizatör, görünen oyuncuyu kadroya ekleyebilir ve başkasını çıkarabilir.

alter table public.profiles
  add column if not exists is_discoverable boolean not null default false;

grant update (is_discoverable) on table public.profiles to authenticated;

create or replace function public.list_players(
  page_offset integer,
  page_limit integer,
  position_query text default null,
  location_query text default null
)
returns setof public.profiles
language sql
stable
security invoker
set search_path = ''
as $$
  select profiles.*
  from public.profiles as profiles
  where profiles.is_discoverable
    and profiles.id is distinct from (select auth.uid())
    and (
      position_query is null
      or btrim(position_query) = ''
      or profiles.position ilike
        '%' || replace(
          replace(
            replace(btrim(position_query), E'\\', E'\\\\'),
            '%',
            E'\\%'
          ),
          '_',
          E'\\_'
        ) || '%'
        escape E'\\'
    )
    and (
      location_query is null
      or btrim(location_query) = ''
      or profiles.location ilike
        '%' || replace(
          replace(
            replace(btrim(location_query), E'\\', E'\\\\'),
            '%',
            E'\\%'
          ),
          '_',
          E'\\_'
        ) || '%'
        escape E'\\'
    )
  order by
    case
      when nullif(btrim(coalesce(profiles.position, '')), '') is null
        or nullif(btrim(coalesce(profiles.location, '')), '') is null
      then 1
      else 0
    end,
    nullif(btrim(coalesce(profiles.position, '')), '') nulls last,
    nullif(btrim(coalesce(profiles.location, '')), '') nulls last,
    profiles.display_name,
    profiles.id
  offset greatest(coalesce(page_offset, 0), 0)
  limit least(greatest(coalesce(page_limit, 1), 1), 50);
$$;

revoke all on function public.list_players(integer, integer, text, text) from public, anon;
grant execute on function public.list_players(integer, integer, text, text) to authenticated;

-- Organizatör başkasını ekleyebilsin. Kişisel çevrede bu ekleme davet şartını geçsin.
create or replace function public.guard_match_participant_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  match_data public.matches%rowtype;
  participant_count integer;
  caller_id uuid := auth.uid();
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  select * into match_data
  from public.matches
  where id = new.match_id
  for update;

  if not found then
    raise exception 'Maç bulunamadı.';
  end if;

  if new.user_id <> caller_id
     and match_data.organizer_id is distinct from caller_id then
    raise exception 'Yalnızca organizatör başka oyuncu ekleyebilir.';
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
     and match_data.organizer_id is distinct from caller_id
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

create or replace function public.add_match_player(
  p_match_id uuid,
  p_player_id uuid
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

  if p_player_id = caller_id then
    raise exception 'Kendinizi bu yolla ekleyemezsiniz.';
  end if;

  if not exists (
    select 1 from public.matches
    where id = p_match_id
      and organizer_id = caller_id
  ) then
    raise exception 'Yalnızca organizatör oyuncu ekleyebilir.';
  end if;

  if not exists (
    select 1 from public.profiles
    where id = p_player_id
      and is_discoverable
  ) then
    raise exception 'Bu oyuncu aramada görünmüyor.';
  end if;

  if exists (
    select 1 from public.match_participants
    where match_id = p_match_id
      and user_id = p_player_id
  ) then
    raise exception 'Bu oyuncu zaten kadroda.';
  end if;

  insert into public.match_participants (match_id, user_id)
  values (p_match_id, p_player_id);
end;
$$;

revoke all on function public.add_match_player(uuid, uuid) from public, anon;
grant execute on function public.add_match_player(uuid, uuid) to authenticated;

create or replace function public.remove_match_player(
  p_match_id uuid,
  p_player_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  removed_count integer;
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if not exists (
    select 1 from public.matches
    where id = p_match_id
      and organizer_id = caller_id
  ) then
    raise exception 'Yalnızca organizatör oyuncu çıkarabilir.';
  end if;

  if p_player_id = caller_id then
    raise exception 'Organizatör kendi kadrosundan çıkarılamaz.';
  end if;

  delete from public.match_lineup
  where match_id = p_match_id
    and user_id = p_player_id;

  delete from public.match_participants
  where match_id = p_match_id
    and user_id = p_player_id;

  get diagnostics removed_count = row_count;
  if removed_count = 0 then
    raise exception 'Oyuncu bu maçta değil.';
  end if;
end;
$$;

revoke all on function public.remove_match_player(uuid, uuid) from public, anon;
grant execute on function public.remove_match_player(uuid, uuid) to authenticated;

notify pgrst, 'reload schema';
