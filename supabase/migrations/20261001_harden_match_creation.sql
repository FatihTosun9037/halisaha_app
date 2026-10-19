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

create trigger match_participants_ensure_profile
before insert on public.match_participants
for each row execute function public.ensure_profile_exists_for_user();

create trigger matches_ensure_organizer_profile
before insert on public.matches
for each row execute function public.ensure_profile_exists_for_user();

alter table public.profiles enable row level security;

create policy "Users can create their own profile"
on public.profiles for insert to authenticated
with check (id = (select auth.uid()));
