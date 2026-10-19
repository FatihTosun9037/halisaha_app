-- K1: rating, matches_played ve avatar_url istemciden UPDATE edilemez.
-- Postgres RLS satır seçer, sütun seçemez. Sütun kilidi GRANT ile, ikinci katman tetikleyici ile uygulanır.
-- submit_player_rating security definer olduğu için current_user authenticated değildir ve puan yazmaya devam eder.

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
on public.profiles for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

revoke insert, update on table public.profiles from public, anon, authenticated;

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
  position
) on table public.profiles to authenticated;

create or replace function public.protect_profile_trust_columns()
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

drop trigger if exists profiles_protect_trust_columns on public.profiles;
create trigger profiles_protect_trust_columns
before update on public.profiles
for each row execute function public.protect_profile_trust_columns();

revoke all on function public.protect_profile_trust_columns() from public, anon, authenticated;

-- K2: Maç satırı yalnızca create_match ile eklenir. Fonksiyon tablo sahibi olarak çalışır.
drop policy if exists "Users can create matches as themselves" on public.matches;
revoke insert on table public.matches from public, anon, authenticated;

-- K3: Saklanan telefon, normalizePhoneNumber çıktısıyla aynıdır: + ile başlar, 10-15 rakam, ilk rakam 0 olamaz.
update public.profile_contacts as contacts
set phone_number = normalized.phone_number
from (
  select
    user_id,
    case
      when char_length(digits) = 11 and left(digits, 1) = '0'
        then '+90' || substring(digits from 2)
      when char_length(digits) = 10 and left(digits, 1) = '5'
        then '+90' || digits
      when char_length(digits) between 10 and 15 and left(digits, 1) <> '0'
        then '+' || digits
      else null
    end as phone_number
  from (
    select
      user_id,
      regexp_replace(phone_number, '\D', '', 'g') as digits
    from public.profile_contacts
  ) as extracted
) as normalized
where contacts.user_id = normalized.user_id
  and normalized.phone_number is not null
  and contacts.phone_number is distinct from normalized.phone_number;

do $$
declare
  invalid_count integer;
begin
  select count(*) into invalid_count
  from public.profile_contacts
  where phone_number !~ '^[+][1-9][0-9]{9,14}$';

  if invalid_count > 0 then
    raise exception '% telefon kaydı E.164 biçimine çevrilemedi.', invalid_count;
  end if;
end;
$$;

alter table public.profile_contacts
  drop constraint if exists profile_contacts_phone_number_check;

alter table public.profile_contacts
  drop constraint if exists profile_contacts_phone_number_format;

alter table public.profile_contacts
  add constraint profile_contacts_phone_number_format
  check (phone_number ~ '^[+][1-9][0-9]{9,14}$');
