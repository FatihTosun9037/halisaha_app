-- Giris yapmamis rol, SECURITY DEFINER fonksiyonlari REST ile cagiramamali.
-- guard_match_participant_insert bir tetikleyicidir; disaridan cagrilmaz.
-- Oturum acmis kullanicinin yetkisi durur. Uygulama RPC'leri calismaya devam eder.
-- SQL Editor'da bir kez calistirin.

do $$
declare
  fn regprocedure;
begin
  for fn in
    select p.oid::regprocedure
    from pg_proc as p
    join pg_namespace as n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and p.prokind = 'f'
  loop
    execute format('grant execute on function %s to authenticated', fn);
    execute format('revoke all on function %s from public, anon', fn);
    raise notice 'anon kapatildi: %', fn;
  end loop;
end;
$$;
