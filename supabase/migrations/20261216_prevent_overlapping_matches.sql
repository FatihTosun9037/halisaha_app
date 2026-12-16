-- ---------------------------------------------------------------------------
-- Saat çakışması kontrolü.
--
-- Bir oyuncu, farklı sahalarda da olsa başlangıç saatleri arasında 1 saatten
-- az fark olan iki açık maçta aynı anda yer alamaz. Kural katılım tetikleyicisine
-- eklendiği için normal katılım, davet kabulü ve create_match ile organizatörün
-- kendi maçına eklenmesi aynı kontrolden geçer.
-- ---------------------------------------------------------------------------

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

  -- Aynı oyuncu, farklı sahada da olsa saati çakışan iki maçta yer alamaz.
  -- Maçlar ~1 saat sürdüğü için başlangıçları arasında 1 saatten az fark varsa
  -- çakışma sayılır. Kullanıcı bazlı kilit, aynı anda iki farklı maça gönderilen
  -- katılım isteklerinin ikisinin birden geçmesini önler.
  perform pg_advisory_xact_lock(hashtext('match_join:' || new.user_id::text));

  if exists (
    select 1
    from public.match_participants mp
    join public.matches m on m.id = mp.match_id
    where mp.user_id = new.user_id
      and m.id <> new.match_id
      and m.status = 'open'
      and m.starts_at > match_data.starts_at - interval '1 hour'
      and m.starts_at < match_data.starts_at + interval '1 hour'
  ) then
    raise exception 'Bu saatte katıldığın başka bir maç var.';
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
