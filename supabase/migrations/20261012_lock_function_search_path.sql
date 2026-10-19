-- public.players_for_format ve ayni durumdaki fonksiyonlar.
-- search_path kilitli degilse rol, arama yolunu degistirip baska bir semadaki
-- tabloya yonlenebilir. SQL Editor'da bir kez calistirin.
-- Fonksiyon govdesi degismez. Yol public semasina sabitlenir.

do $$
declare
  fn regprocedure;
begin
  for fn in
    select p.oid::regprocedure
    from pg_proc as p
    join pg_namespace as n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prokind = 'f'
      and not exists (
        select 1
        from pg_depend as d
        where d.objid = p.oid
          and d.deptype = 'e'
      )
      and not exists (
        select 1
        from unnest(coalesce(p.proconfig, array[]::text[])) as cfg
        where cfg like 'search_path=%'
      )
  loop
    execute format('alter function %s set search_path = public', fn);
    raise notice 'search_path kilitlendi: %', fn;
  end loop;
end;
$$;
