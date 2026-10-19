-- matches DELETE icin iki permissive politika vardi:
-- "Kullanıcılar kendi maçlarını silebilir" ve
-- "Organizers can delete their own matches".
-- Ikisi de organizatorun kendi macini silmesini saglar. Biri kalir.
-- SQL Editor'da bir kez calistirin.

do $$
begin
  if not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'matches'
      and policyname = 'Organizers can delete their own matches'
      and cmd = 'DELETE'
  ) then
    create policy "Organizers can delete their own matches"
    on public.matches for delete to authenticated
    using (organizer_id = (select auth.uid()));
  end if;
end
$$;

drop policy if exists "Kullanıcılar kendi maçlarını silebilir" on public.matches;
