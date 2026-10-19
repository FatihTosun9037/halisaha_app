-- RLS uyarisi: auth.uid() her satirda yeniden calisiyor.
-- SQL Editor'da bir kez calistirin. schema.sql yeniden calistirilmaz.
-- public semasindaki her politikada auth.uid(), auth.role(), auth.jwt()
-- ve current_setting() cagrisi (select ...) icine alinir. Izinler degismez.

create or replace function public.is_match_member(target_match uuid)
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

create or replace function public.is_invited_to_match(target_match uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (select auth.uid()) is not null
    and exists (
      select 1
      from public.match_invites
      where match_invites.match_id = target_match
        and match_invites.invited_user_id = (select auth.uid())
    );
$$;

create or replace function pg_temp.wrap_rls_expr(expr text)
returns text
language plpgsql
immutable
as $$
declare
  result text := expr;
  fn text;
begin
  if expr is null then
    return null;
  end if;

  foreach fn in array array['uid', 'role', 'jwt', 'email']
  loop
    result := replace(result, '(select auth.' || fn || '())', '##auth_' || fn || '##');
    result := replace(result, 'auth.' || fn || '()', '(select auth.' || fn || '())');
    result := replace(result, '##auth_' || fn || '##', '(select auth.' || fn || '())');
  end loop;

  result := replace(result, '(select current_setting(', '##current_setting##');
  result := regexp_replace(
    result,
    'current_setting\s*\(((?:[^()]|\([^()]*\))*)\)',
    '(select current_setting(\1))',
    'g'
  );
  result := replace(result, '##current_setting##', '(select current_setting(');
  result := replace(result, '(select (select current_setting(', '(select current_setting(');
  return result;
end;
$$;

do $$
declare
  pol record;
  new_qual text;
  new_check text;
  roles_sql text;
  ddl text;
begin
  for pol in
    select *
    from pg_policies
    where schemaname = 'public'
    order by tablename, policyname
  loop
    new_qual := pg_temp.wrap_rls_expr(pol.qual);
    new_check := pg_temp.wrap_rls_expr(pol.with_check);
    if new_qual is not distinct from pol.qual
       and new_check is not distinct from pol.with_check then
      continue;
    end if;

    if pol.roles = array['public']::name[] then
      roles_sql := 'public';
    else
      select string_agg(quote_ident(role_name::text), ', ')
      into roles_sql
      from unnest(pol.roles) as role_name;
    end if;

    execute format(
      'drop policy %I on %I.%I',
      pol.policyname,
      pol.schemaname,
      pol.tablename
    );

    ddl := format(
      'create policy %I on %I.%I as %s for %s to %s',
      pol.policyname,
      pol.schemaname,
      pol.tablename,
      lower(pol.permissive),
      pol.cmd,
      roles_sql
    );
    if new_qual is not null then
      ddl := ddl || format(' using (%s)', new_qual);
    end if;
    if new_check is not null then
      ddl := ddl || format(' with check (%s)', new_check);
    end if;
    execute ddl;

    raise notice 'Guncellendi: %.% / %', pol.schemaname, pol.tablename, pol.policyname;
  end loop;
end;
$$;
