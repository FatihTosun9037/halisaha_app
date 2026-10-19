-- public.fields PostgREST'e acik ama RLS kapaliysa uyarinin giderilmesi.
-- SQL Editor'da bir kez calistirin. schema.sql yeniden calistirilmaz.
-- Oturum acmis kullanici sahalari okumaya devam eder. Istemci saha satiri yazamaz.

alter table public.fields enable row level security;

do $$
begin
  if not exists (
    select 1
    from pg_policies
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

revoke all on table public.fields from public, anon;
grant select on table public.fields to authenticated;
