-- Bu dosya bos bir Supabase projesinin ilk kurulum semasidir.
-- Mevcut veritabaninda tekrar calistirmak yerine supabase/migrations altindaki
-- tarihli migration dosyalarini kullanin.

-- Uygulama profilleri. id, Supabase Auth kullanici kimligiyle aynidir.
-- Auth kullanicisi silinirse ilgili profil ve profile bagli veriler de silinir.
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 2 and 80),
  avatar_url text,
  location text,
  position text,
  matches_played integer not null default 0 check (matches_played >= 0),
  rating numeric not null default 0,
  is_discoverable boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Telefon numaralari profillerden ayri tutulur; boylece genel profil sorgularinda
-- telefon bilgisi yayinlanmaz. Numaralar yalnizca ayni maca katilanlara RPC ile acilir.
create table public.profile_contacts (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  phone_number text not null
    constraint profile_contacts_phone_number_format
    check (phone_number ~ '^[+][1-9][0-9]{9,14}$'),
  updated_at timestamptz not null default now()
);

-- Uygulamada listelenen halisaha kayitlari.
create table public.fields (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  location text not null check (char_length(location) between 2 and 200),
  rating numeric not null default 0,
  hourly_fee text not null default 'Belirtilmedi',
  is_open boolean not null default true,
  created_at timestamptz not null default now(),
  unique (name, location)
);

-- Mac ilanlari. location okunabilir adres metnidir; latitude/longitude harita icindir.
-- status yalnizca open, cancelled veya completed degerlerinden birini alabilir.
create table public.matches (
  id uuid primary key default gen_random_uuid(),
  organizer_id uuid not null references public.profiles (id) on delete cascade,
  title text not null check (char_length(title) between 3 and 100),
  starts_at timestamptz not null,
  location text not null check (char_length(location) between 2 and 200),
  max_players smallint not null check (max_players between 2 and 30),
  needed_position text,
  fee_per_person text,
  latitude double precision,
  longitude double precision,
  status text not null default 'open'
    check (status in ('open', 'cancelled', 'completed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Maca katilan kullanicilar. Bir kullanici ayni maca bir kez eklenebilir;
-- birincil anahtar bu tekrari engeller.
create table public.match_participants (
  match_id uuid not null references public.matches (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (match_id, user_id)
);

-- Mac basina verilen oyuncu puanlari. Her puanlayan, ayni mactaki ayni oyuncuya
-- tek puan kaydeder; yeni deger mevcut puani gunceller. Kendi kendine puan yasaktir.
create table public.player_ratings (
  match_id uuid not null references public.matches (id) on delete cascade,
  rater_id uuid not null references public.profiles (id) on delete cascade,
  rated_user_id uuid not null references public.profiles (id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (match_id, rater_id, rated_user_id),
  check (rater_id <> rated_user_id)
);

-- Listeleme ve iliski sorgularinda sik kullanilan kolonlar icin indeksler.
create index matches_starts_at_idx on public.matches (starts_at);
create index matches_organizer_id_idx on public.matches (organizer_id);
create index matches_status_idx on public.matches (status);
create index match_participants_user_id_idx on public.match_participants (user_id);
create index fields_location_idx on public.fields (location);
create index player_ratings_rated_user_id_idx on public.player_ratings (rated_user_id);

-- Profil veya mac guncellendiginde updated_at alanini otomatik yeniler.
create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- Guncelleme zamanini ilgili tablolarda otomatik uygula.
create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

create trigger matches_set_updated_at
before update on public.matches
for each row execute function public.set_updated_at();

-- Google/Auth ile yeni kullanici acilinca public.profiles satiri da olusturulur.
-- Isim metadata veya e-postadan alinir; uygun isim yoksa Oyuncu kullanilir.
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  profile_name text;
begin
  profile_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
    nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
    nullif(trim(split_part(coalesce(new.email, ''), '@', 1)), ''),
    'Oyuncu'
  );

  if char_length(profile_name) < 2 then
    profile_name := 'Oyuncu';
  end if;

  insert into public.profiles (id, display_name, avatar_url)
  values (
    new.id,
    left(profile_name, 80),
    new.raw_user_meta_data ->> 'avatar_url'
  );
  return new;
end;
$$;

-- Auth kullanicisi ilk olusturuldugunda profil olusturma fonksiyonunu cagirir.
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- Gelistirme ve ilk kullanim icin ornek saha verileri.
insert into public.fields (name, location, rating, hourly_fee, is_open)
values
  ('Kampüs Halı Saha 1', 'Merkez Kampüs', 4.6, '400 TL', true),
  ('Kampüs Halı Saha 2', 'Merkez Kampüs', 4.3, '350 TL', true),
  ('Doğu Kampüs Mini Saha', 'Doğu Kampüs', 4.1, '300 TL', true),
  ('Kapalı Spor Tesisi', 'Batı Kampüs', 4.8, '500 TL', false);

-- RLS (Row Level Security) tablolara erisimi politika bazinda sinirlar.
-- RLS acik olup uygun politika yoksa erisim varsayilan olarak reddedilir.
alter table public.profiles enable row level security;
alter table public.profile_contacts enable row level security;
alter table public.fields enable row level security;
alter table public.matches enable row level security;
alter table public.match_participants enable row level security;
alter table public.player_ratings enable row level security;
-- Puan kayitlari dogrudan okunup yazilamaz; asagidaki yetkili RPC fonksiyonlari kullanilir.
revoke all on table public.player_ratings from public, anon, authenticated;

-- Oturum acmis kullanicilar profil bilgilerini okuyabilir.
create policy "Authenticated users can read profiles"
on public.profiles for select to authenticated
using (true);

-- Kullanici yalnizca kendi Auth kimligiyle profil olusturabilir.
create policy "Users can create their own profile"
on public.profiles for insert to authenticated
with check (id = (select auth.uid()));

-- Kullanici yalnizca kendi profil satirini guncelleyebilir.
-- rating, matches_played ve avatar_url bu politikayla degil, asagidaki
-- sutun yetkisi ve tetikleyici ile kilitlenir. RLS satır bazlidir.
create policy "Users can update their own profile"
on public.profiles for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

revoke insert, update on table public.profiles from public, anon, authenticated;

grant select on table public.profiles to authenticated;

grant insert (
  id,
  display_name,
  avatar_url,
  location,
  position
) on table public.profiles to authenticated;

grant update (
  display_name,
  location,
  position,
  is_discoverable
) on table public.profiles to authenticated;

-- Istemci rolu guven alanlarini degistirirse islemi reddeder.
-- security invoker: current_user cagiran roldur. submit_player_rating
-- security definer oldugu icin bu kontrolun disinda kalir.
create function public.protect_profile_trust_columns()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user in ('authenticated', 'anon', 'authenticator')
     and (
       new.rating is distinct from old.rating
       or new.matches_played is distinct from old.matches_played
       or new.avatar_url is distinct from old.avatar_url
     ) then
    raise exception 'Puan, maç sayısı ve profil görseli doğrudan güncellenemez.';
  end if;

  return new;
end;
$$;

create trigger profiles_protect_trust_columns
before update on public.profiles
for each row execute function public.protect_profile_trust_columns();

revoke all on function public.protect_profile_trust_columns() from public, anon, authenticated;

-- Telefon numarasina dogrudan yalnizca numaranin sahibi erisebilir.
create policy "Users can read their own contact"
on public.profile_contacts for select to authenticated
using (user_id = (select auth.uid()));

-- Kullanici telefon numarasini kendi kaydi icin ekleyebilir veya yenileyebilir.
create policy "Users can insert their own contact"
on public.profile_contacts for insert to authenticated
with check (user_id = (select auth.uid()));

create policy "Users can update their own contact"
on public.profile_contacts for update to authenticated
using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));

grant select, insert, update on public.profile_contacts to authenticated;

-- Oturum acmis kullanicilar saha kayitlarini okuyabilir.
create policy "Authenticated users can read fields"
on public.fields for select to authenticated
using (true);

-- Oturum acmis kullanicilar mac ilanlarini okuyabilir.
create policy "Authenticated users can read matches"
on public.matches for select to authenticated
using (true);

-- Mac satiri yalnizca public.create_match ile eklenir.
-- authenticated rolunun dogrudan INSERT yetkisi yoktur.
revoke insert on table public.matches from public, anon, authenticated;
grant select, update, delete on table public.matches to authenticated;

-- Maci yalnizca organizatoru guncelleyebilir veya silebilir.
create policy "Organizers can update their own matches"
on public.matches for update to authenticated
using (organizer_id = (select auth.uid()))
with check (organizer_id = (select auth.uid()));

create policy "Organizers can delete their own matches"
on public.matches for delete to authenticated
using (organizer_id = (select auth.uid()));

-- Oturum acmis kullanicilar mac katilimci listelerini okuyabilir.
create policy "Authenticated users can read participants"
on public.match_participants for select to authenticated
using (true);

-- Katilimci kendisini ekleyebilir; kapasite ve tarih kontrolu ayrica trigger'da yapilir.
create policy "Users can join as themselves"
on public.match_participants for insert to authenticated
with check (user_id = (select auth.uid()));

create policy "Users or organizers can remove a participant"
on public.match_participants for delete to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1
    from public.matches
    where matches.id = match_participants.match_id
      and matches.organizer_id = (select auth.uid())
  )
);

-- Eski/eksik profil kaydi olan kullanici mac veya katilim eklerse basit profil olusturur.
-- Bu trigger profil bilgisinin bulunmasini saglar; Auth kullanicisini olusturmaz.
create function public.ensure_profile_exists_for_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1
    from public.profiles p
    where p.id = coalesce(new.user_id, new.organizer_id)
  ) then
    insert into public.profiles (id, display_name, avatar_url)
    values (
      coalesce(new.user_id, new.organizer_id),
      'Oyuncu',
      null
    )
    on conflict (id) do nothing;
  end if;

  return new;
end;
$$;

-- Mac veya katilim eklenmeden once profil yoksa otomatik olustur.
create trigger match_participants_ensure_profile
before insert on public.match_participants
for each row execute function public.ensure_profile_exists_for_user();

create trigger matches_ensure_organizer_profile
before insert on public.matches
for each row execute function public.ensure_profile_exists_for_user();

-- Katilim eklenmeden once sunucu tarafinda kimlik, mac durumu, telefon ve kapasiteyi dogrular.
-- Mac satirindaki FOR UPDATE kilidi eszamanli katilimlarin kontenjani asmasini engeller.
create function public.guard_match_participant_insert()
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

-- Her katilim INSERT islemini yukaridaki kurallardan gecirir.
create trigger match_participants_guard_insert
before insert on public.match_participants
for each row execute function public.guard_match_participant_insert();

-- Maci ve organizator katilimini tek veritabani islemi/transaction icinde olusturur.
-- Boylece ikinci adim basarisiz olursa yari olusmus ilan kalmaz.
create function public.create_match(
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

-- RPC'leri anonim erisime kapat, yalnizca oturum acmis kullanicilara ac.
revoke all on function public.create_match(text, timestamptz, text, smallint, text, text, double precision, double precision) from public, anon;
grant execute on function public.create_match(text, timestamptz, text, smallint, text, text, double precision, double precision) to authenticated;

-- Telefonlari yalnizca ilgili maca katilmis bir kullaniciya dondurur.
-- Telefon tablosu RLS ile kapali oldugundan bu kontrollu RPC kullanilir.
create function public.get_match_contacts(requested_match_id uuid)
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

-- Oturum sahibinin hedef oyuncuyla birlikte katildigi gecmis maclari listeler.
-- Daha once verilmis puan varsa arayuzun duzenleyebilmesi icin onu da dondurur.
create function public.list_rateable_matches(requested_player_id uuid)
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

-- Puan gonderimini sunucuda dogrular ve kaydeder:
-- iki kullanici da maca katilmis olmali, mac gecmiste olmali, puan 1-5 olmali.
-- Ayni maca tekrar puan verilirse kayit cogaltilmaz, mevcut deger guncellenir.
create function public.submit_player_rating(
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

-- Keşfet listesi. Mevki ve konum süzgeci sayfalamayla birlikte sunucuda uygulanır.
-- İkisi de dolu olan profiller önde, eksik olanlar sonda gelir.
create function public.list_players(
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

-- Mac sohbeti. Mesaj, mac silinince birlikte silinir.
-- Okuma ve yazma yalnizca organizator ile katilimcilara aciktir.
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
  select (select auth.uid()) is not null
    and (
      exists (
        select 1
        from public.matches
        where matches.id = target_match
          and matches.organizer_id = (select auth.uid())
      )
      or exists (
        select 1
        from public.match_participants
        where match_participants.match_id = target_match
          and match_participants.user_id = (select auth.uid())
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

-- Sohbet bildirimi. Mesaji yazan kisiye satır acilmaz.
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

-- Saha yorumu. Ortalama fields.rating alanina yazilir.
create table public.field_reviews (
  field_id uuid not null references public.fields (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  body text not null check (char_length(btrim(body)) between 3 and 400),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (field_id, user_id)
);

create index field_reviews_field_created_idx
  on public.field_reviews (field_id, created_at desc);

alter table public.field_reviews enable row level security;

create policy "Authenticated users can read field reviews"
on public.field_reviews for select to authenticated
using (true);

revoke all on table public.field_reviews from public, anon, authenticated;
grant select on table public.field_reviews to authenticated;

create function public.submit_field_review(
  p_field_id uuid,
  p_rating smallint,
  p_body text
)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  clean_body text := btrim(coalesce(p_body, ''));
  average_rating numeric;
begin
  if caller_id is null then
    raise exception 'Oturum bulunamadı.';
  end if;

  if p_rating is null or p_rating not between 1 and 5 then
    raise exception 'Puan 1 ile 5 arasında olmalıdır.';
  end if;

  if char_length(clean_body) < 3 or char_length(clean_body) > 400 then
    raise exception 'Yorum 3 ile 400 karakter arasında olmalıdır.';
  end if;

  if not exists (select 1 from public.fields where id = p_field_id) then
    raise exception 'Saha bulunamadı.';
  end if;

  if not exists (select 1 from public.profiles where id = caller_id) then
    raise exception 'Profil bulunamadı.';
  end if;

  insert into public.field_reviews (field_id, user_id, rating, body)
  values (p_field_id, caller_id, p_rating, clean_body)
  on conflict (field_id, user_id) do update
    set rating = excluded.rating,
        body = excluded.body,
        updated_at = now();

  select round(avg(field_reviews.rating)::numeric, 1)
    into average_rating
  from public.field_reviews
  where field_id = p_field_id;

  update public.fields
  set rating = coalesce(average_rating, 0)
  where id = p_field_id;

  return coalesce(average_rating, 0);
end;
$$;

revoke all on function public.submit_field_review(uuid, smallint, text) from public, anon;
grant execute on function public.submit_field_review(uuid, smallint, text) to authenticated;
