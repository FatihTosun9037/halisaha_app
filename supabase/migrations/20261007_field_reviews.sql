-- Saha puanı ve yorumu. Ortalama fields.rating içine yazılır.
-- Doğrudan tabloya yazılmaz; submit_field_review kullanılır.

create table if not exists public.field_reviews (
  field_id uuid not null references public.fields (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  body text not null check (char_length(btrim(body)) between 3 and 400),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (field_id, user_id)
);

create index if not exists field_reviews_field_created_idx
  on public.field_reviews (field_id, created_at desc);

alter table public.field_reviews enable row level security;

drop policy if exists "Authenticated users can read field reviews" on public.field_reviews;
create policy "Authenticated users can read field reviews"
on public.field_reviews for select to authenticated
using (true);

revoke all on table public.field_reviews from public, anon, authenticated;
grant select on table public.field_reviews to authenticated;

create or replace function public.submit_field_review(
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

notify pgrst, 'reload';
