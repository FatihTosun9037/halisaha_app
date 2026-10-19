alter table public.profiles
  add column if not exists location text,
  add column if not exists position text,
  add column if not exists matches_played integer not null default 0,
  add column if not exists rating numeric not null default 0;

alter table public.matches
  add column if not exists needed_position text,
  add column if not exists fee_per_person text,
  add column if not exists latitude double precision,
  add column if not exists longitude double precision;

create table if not exists public.fields (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  location text not null check (char_length(location) between 2 and 200),
  rating numeric not null default 0,
  hourly_fee text not null default 'Belirtilmedi',
  is_open boolean not null default true,
  created_at timestamptz not null default now(),
  unique (name, location)
);

create index if not exists fields_location_idx on public.fields (location);
create index if not exists matches_status_idx on public.matches (status);

alter table public.fields enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'fields'
      and policyname = 'Authenticated users can read fields'
  ) then
    create policy "Authenticated users can read fields"
    on public.fields for select to authenticated
    using (true);
  end if;
end
$$;

insert into public.fields (name, location, rating, hourly_fee, is_open)
values
  ('Kampüs Halı Saha 1', 'Merkez Kampüs', 4.6, '400 TL', true),
  ('Kampüs Halı Saha 2', 'Merkez Kampüs', 4.3, '350 TL', true),
  ('Doğu Kampüs Mini Saha', 'Doğu Kampüs', 4.1, '300 TL', true),
  ('Kapalı Spor Tesisi', 'Batı Kampüs', 4.8, '500 TL', false)
on conflict (name, location) do nothing;
