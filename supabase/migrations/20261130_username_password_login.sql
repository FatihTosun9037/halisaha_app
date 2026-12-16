-- Kullanıcı adı + şifre ile giriş.
--
-- 1. profiles.username: benzersiz, küçük harf, 3-20 karakter. Google ile gelen
--    eski hesaplarda boş kalabilir.
-- 2. handle_new_user: e-posta/şifre kaydında metadata'daki kullanıcı adını
--    doğrulayıp profile yazar. Kurala uymayan ad kaydı tamamen reddeder;
--    aynı ad alınmışsa benzersizlik kuralı kaydı durdurur.
-- 3. is_username_available: kayıt formunun yazarken sorduğu fonksiyon.
--
-- Kullanıcı adından e-postaya çeviri veritabanında değil, username-login Edge
-- Function'ında service role ile yapılır; böylece istemciye hiç e-posta dönmez.

alter table public.profiles
  add column if not exists username text;

alter table public.profiles
  drop constraint if exists profiles_username_format;

alter table public.profiles
  add constraint profiles_username_format check (
    username is null
    or (
      username ~ '^[a-z0-9_][a-z0-9_.]{1,18}[a-z0-9_]$'
      and position('..' in username) = 0
    )
  );

create unique index if not exists profiles_username_key
  on public.profiles (username);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  profile_name text;
  profile_username text;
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

  profile_username := nullif(
    lower(trim(new.raw_user_meta_data ->> 'username')),
    ''
  );

  if profile_username is not null and (
    profile_username !~ '^[a-z0-9_][a-z0-9_.]{1,18}[a-z0-9_]$'
    or position('..' in profile_username) > 0
  ) then
    raise exception 'invalid_username' using errcode = '22023';
  end if;

  insert into public.profiles (id, display_name, avatar_url, username)
  values (
    new.id,
    left(profile_name, 80),
    new.raw_user_meta_data ->> 'avatar_url',
    profile_username
  );
  return new;
end;
$$;

create or replace function public.is_username_available(p_username text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    lower(trim(p_username)) ~ '^[a-z0-9_][a-z0-9_.]{1,18}[a-z0-9_]$'
    and position('..' in lower(trim(p_username))) = 0
    and not exists (
      select 1
      from public.profiles p
      where p.username = lower(trim(p_username))
    );
$$;

revoke all on function public.is_username_available(text) from public;
grant execute on function public.is_username_available(text)
  to anon, authenticated;
