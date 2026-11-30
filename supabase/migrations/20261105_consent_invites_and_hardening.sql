-- Rıza tabanlı kadro daveti ve güvenlik sıkılaştırmaları.
-- Supabase SQL Editor'da bir kez çalıştırın. Tekrar çalıştırmak güvenlidir.
--
-- 1. Organizatör artık oyuncuyu doğrudan kadroya ekleyemez; davet gönderir.
--    Oyuncu kabul edene kadar katılımcı sayılmaz ve telefonu görünmez.
-- 2. Telefonla davette eşleşen kullanıcının kimliği organizatöre açılmaz.
-- 3. Organizatör maç satırında yalnızca güvenli kolonları güncelleyebilir.
-- 4. create_match tarihi sunucuda da doğrular; eski 8 parametreli imza kalkar.
-- 5. Cihaz jetonu oturumdaki kullanıcıya RPC ile bağlanır.
-- 6. Kadrodan çıkan oyuncunun diziliş satırı da silinir.

-- ---------------------------------------------------------------------------
-- 1. Kadro davetleri
-- ---------------------------------------------------------------------------

create table if not exists public.match_player_invites (
  match_id uuid not null references public.matches (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  invited_by uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (match_id, user_id)
);

create index if not exists match_player_invites_user_idx
  on public.match_player_invites (user_id);

alter table public.match_player_invites enable row level security;

drop policy if exists "Invitees and organizers can read player invites"
  on public.match_player_invites;
create policy "Invitees and organizers can read player invites"
on public.match_player_invites for select to authenticated
using (
  user_id = (select auth.uid())
  or invited_by = (select auth.uid())
);

-- Yazma yalnızca aşağıdaki RPC'lerle yapılır.
revoke all on table public.match_player_invites from public, anon, authenticated;
grant select on table public.match_player_invites to authenticated;

-- Eski doğrudan ekleme fonksiyonu kalkar. Eski uygulama sürümleri sessizce
-- "eklendi" demek yerine açık hata alır.
drop function if exists public.add_match_player(uuid, uuid);

create or replace function public.invite_match_player(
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
  match_data public.matches%rowtype;
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if p_player_id = caller_id then
    raise exception 'Kendinizi davet edemezsiniz.';
  end if;

  select * into match_data
  from public.matches
  where id = p_match_id;

  if not found or match_data.organizer_id is distinct from caller_id then
    raise exception 'Yalnızca organizatör oyuncu davet edebilir.';
  end if;

  if match_data.status <> 'open' or match_data.starts_at <= now() then
    raise exception 'Bu maç davete açık değil.';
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

  insert into public.match_player_invites (match_id, user_id, invited_by)
  values (p_match_id, p_player_id, caller_id)
  on conflict (match_id, user_id) do nothing;
end;
$$;

revoke all on function public.invite_match_player(uuid, uuid) from public, anon;
grant execute on function public.invite_match_player(uuid, uuid) to authenticated;

-- Oturum sahibinin bekleyen davetleri: kadro daveti + telefonla davet.
create or replace function public.list_my_match_invites()
returns table (
  match_id uuid,
  match_title text,
  starts_at timestamptz,
  location text,
  organizer_name text
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    m.id,
    m.title,
    m.starts_at,
    m.location,
    coalesce(organizer.display_name, 'Organizatör')
  from public.matches as m
  left join public.profiles as organizer on organizer.id = m.organizer_id
  where (select auth.uid()) is not null
    and m.status = 'open'
    and m.starts_at > now()
    and (
      exists (
        select 1 from public.match_player_invites as pi
        where pi.match_id = m.id
          and pi.user_id = (select auth.uid())
      )
      or exists (
        select 1 from public.match_invites as mi
        where mi.match_id = m.id
          and mi.invited_user_id = (select auth.uid())
      )
    )
    and not exists (
      select 1 from public.match_participants as mp
      where mp.match_id = m.id
        and mp.user_id = (select auth.uid())
    )
  order by m.starts_at;
$$;

revoke all on function public.list_my_match_invites() from public, anon;
grant execute on function public.list_my_match_invites() to authenticated;

create or replace function public.accept_match_invite(p_match_id uuid)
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

  if not exists (
    select 1 from public.match_player_invites
    where match_id = p_match_id and user_id = caller_id
  ) and not exists (
    select 1 from public.match_invites
    where match_id = p_match_id and invited_user_id = caller_id
  ) then
    raise exception 'Bu maç için bekleyen davetiniz yok.';
  end if;

  -- Kapasite, tarih, telefon ve çevre kontrolleri katılım tetikleyicisinde.
  insert into public.match_participants (match_id, user_id)
  values (p_match_id, caller_id)
  on conflict (match_id, user_id) do nothing;

  delete from public.match_player_invites
  where match_id = p_match_id and user_id = caller_id;
end;
$$;

revoke all on function public.accept_match_invite(uuid) from public, anon;
grant execute on function public.accept_match_invite(uuid) to authenticated;

create or replace function public.decline_match_invite(p_match_id uuid)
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

  delete from public.match_player_invites
  where match_id = p_match_id and user_id = caller_id;

  delete from public.match_invites
  where match_id = p_match_id and invited_user_id = caller_id;
end;
$$;

revoke all on function public.decline_match_invite(uuid) from public, anon;
grant execute on function public.decline_match_invite(uuid) to authenticated;

-- Davetli, maçı listede görebilsin (çevre maçları için gerekli).
create or replace function public.is_invited_to_match(target_match uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (select auth.uid()) is not null
    and (
      exists (
        select 1
        from public.match_invites
        where match_invites.match_id = target_match
          and match_invites.invited_user_id = (select auth.uid())
      )
      or exists (
        select 1
        from public.match_player_invites
        where match_player_invites.match_id = target_match
          and match_player_invites.user_id = (select auth.uid())
      )
    );
$$;

revoke all on function public.is_invited_to_match(uuid) from public, anon;
grant execute on function public.is_invited_to_match(uuid) to authenticated;

-- Katılım kuralı: herkes yalnızca kendini ekler. Organizatörün başkasını
-- eklediği yol kapandı; çevre maçında davet şartı iki davet türünü de kabul eder.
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
  if caller_id is null or new.user_id is distinct from caller_id then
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
     )
     and not exists (
       select 1 from public.match_player_invites
       where match_id = new.match_id
         and user_id = new.user_id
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

revoke all on function public.guard_match_participant_insert() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Telefon davetinde kimlik gizliliği
-- ---------------------------------------------------------------------------

-- Organizatör davet listesini görür ama numaranın hangi hesaba ait olduğunu görmez.
revoke select on table public.match_invites from authenticated;
grant select (match_id, phone_number, invited_by, created_at)
  on table public.match_invites to authenticated;

-- Numara uygulamaya sonradan eklenirse bekleyen davetler o kullanıcıya bağlanır.
create or replace function public.link_phone_invites()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.match_invites
  set invited_user_id = new.user_id
  where phone_number = new.phone_number
    and invited_user_id is null;
  return new;
end;
$$;

revoke all on function public.link_phone_invites() from public, anon, authenticated;

drop trigger if exists profile_contacts_link_invites on public.profile_contacts;
create trigger profile_contacts_link_invites
after insert or update of phone_number on public.profile_contacts
for each row execute function public.link_phone_invites();

-- ---------------------------------------------------------------------------
-- 3. Maç güncelleme sınırları
-- ---------------------------------------------------------------------------

-- Kapasite, biçim, tarih, kitle ve organizatör istemciden değişmez.
revoke update on table public.matches from authenticated;
grant update (title, location, needed_position, fee_per_person, latitude, longitude, status)
  on table public.matches to authenticated;

create or replace function public.guard_match_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status is distinct from old.status and old.status <> 'open' then
    raise exception 'İptal edilmiş veya tamamlanmış maç yeniden açılamaz.';
  end if;
  return new;
end;
$$;

revoke all on function public.guard_match_update() from public, anon, authenticated;

drop trigger if exists matches_guard_update on public.matches;
create trigger matches_guard_update
before update on public.matches
for each row execute function public.guard_match_update();

-- ---------------------------------------------------------------------------
-- 4. create_match sunucu doğrulaması
-- ---------------------------------------------------------------------------

drop function if exists public.create_match(
  text, timestamptz, text, smallint, text, text, double precision, double precision
);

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
  clean_title text := btrim(coalesce(p_title, ''));
  clean_location text := btrim(coalesce(p_location, ''));
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if char_length(clean_title) not between 3 and 100 then
    raise exception 'Başlık 3 ile 100 karakter arasında olmalıdır.';
  end if;

  if char_length(clean_location) not between 2 and 200 then
    raise exception 'Konum 2 ile 200 karakter arasında olmalıdır.';
  end if;

  if p_starts_at is null or p_starts_at <= now() - interval '1 minute' then
    raise exception 'Maç tarihi şu andan sonra olmalıdır.';
  end if;

  if p_starts_at > now() + interval '1 year' then
    raise exception 'Maç en fazla bir yıl sonrasına planlanabilir.';
  end if;

  if (p_latitude is null) <> (p_longitude is null)
     or (p_latitude is not null and p_latitude not between -90 and 90)
     or (p_longitude is not null and p_longitude not between -180 and 180) then
    raise exception 'Harita konumu geçersiz.';
  end if;

  if p_format is null or p_format not in ('5v5', '6v6', '7v7', '8v8', '11v11') then
    raise exception 'Kadro biçimi geçersiz.';
  end if;

  if p_audience is null or p_audience not in ('public', 'circle') then
    raise exception 'Etkinlik tipi geçersiz.';
  end if;

  if not exists (
    select 1 from public.profile_contacts
    where user_id = caller_id
  ) then
    raise exception 'Maç oluşturmak için profilinize telefon numarası ekleyin.';
  end if;

  -- p_max_players uyumluluk için durur; kapasite biçimden hesaplanır.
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
    caller_id, clean_title, p_starts_at, clean_location, capacity,
    p_format, p_audience,
    nullif(btrim(coalesce(p_needed_position, '')), ''),
    nullif(btrim(coalesce(p_fee_per_person, '')), ''),
    p_latitude, p_longitude
  ) returning id into created_match_id;

  insert into public.match_participants (match_id, user_id)
  values (created_match_id, caller_id);

  return created_match_id;
end;
$$;

revoke all on function public.create_match(text, timestamptz, text, smallint, text, text, double precision, double precision, text, text) from public, anon;
grant execute on function public.create_match(text, timestamptz, text, smallint, text, text, double precision, double precision, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 5. Cihaz jetonu
-- ---------------------------------------------------------------------------

-- Aynı telefonda hesap değişince jeton satırı eski kullanıcıda kalıyordu ve
-- yeni kullanıcının upsert'i RLS'e takılıyordu. Jeton cihaza aittir; son giriş
-- yapan kullanıcıya taşınır.
create or replace function public.register_device_token(p_token text)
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

  if p_token is null or char_length(p_token) not between 20 and 4096 then
    raise exception 'Cihaz jetonu geçersiz.';
  end if;

  insert into public.device_tokens (token, user_id, updated_at)
  values (p_token, caller_id, now())
  on conflict (token) do update
    set user_id = excluded.user_id,
        updated_at = now();
end;
$$;

revoke all on function public.register_device_token(text) from public, anon;
grant execute on function public.register_device_token(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Kadrodan ayrılma
-- ---------------------------------------------------------------------------

-- Herkes yalnızca kendi katılımını siler; organizatör kendi maçından ayrılamaz.
-- Başkasını çıkarmak remove_match_player RPC'si ile yapılır.
drop policy if exists "Users or organizers can remove a participant"
  on public.match_participants;
drop policy if exists "Users can leave matches they do not organize"
  on public.match_participants;
create policy "Users can leave matches they do not organize"
on public.match_participants for delete to authenticated
using (
  user_id = (select auth.uid())
  and not exists (
    select 1
    from public.matches
    where matches.id = match_participants.match_id
      and matches.organizer_id = (select auth.uid())
  )
);

create or replace function public.cleanup_participant_lineup()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.match_lineup
  where match_id = old.match_id
    and user_id = old.user_id;
  return old;
end;
$$;

revoke all on function public.cleanup_participant_lineup() from public, anon, authenticated;

drop trigger if exists match_participants_cleanup_lineup on public.match_participants;
create trigger match_participants_cleanup_lineup
after delete on public.match_participants
for each row execute function public.cleanup_participant_lineup();

-- ---------------------------------------------------------------------------
-- 7. Profil güvence tetikleyicisi
-- ---------------------------------------------------------------------------

-- Aynı fonksiyon hem matches hem match_participants üzerinde çalışıyor.
-- matches satırında user_id kolonu yok; new.user_id okumak "record new has no
-- field user_id" hatasıyla maç oluşturmayı düşürür. Alan JSON üzerinden okunur.
create or replace function public.ensure_profile_exists_for_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  row_data jsonb := to_jsonb(new);
  target_id uuid := coalesce(
    (row_data ->> 'user_id')::uuid,
    (row_data ->> 'organizer_id')::uuid
  );
begin
  if target_id is not null and not exists (
    select 1
    from public.profiles p
    where p.id = target_id
  ) then
    insert into public.profiles (id, display_name, avatar_url)
    values (target_id, 'Oyuncu', null)
    on conflict (id) do nothing;
  end if;

  return new;
end;
$$;

revoke all on function public.ensure_profile_exists_for_user() from public, anon, authenticated;

notify pgrst, 'reload schema';
