-- Keşfet listesi sunucuda süzülür ve sayfalanır.
-- Mevki veya konumu boş profiller, sayfa içinde değil tüm sonuçta en sona gelir.

create or replace function public.list_players(
  page_offset integer,
  page_limit integer,
  position_query text default null,
  location_query text default null
)
returns setof public.profiles
language sql
stable
security invoker
set search_path = ''
as $$
  select profiles.*
  from public.profiles as profiles
  where (
      position_query is null
      or btrim(position_query) = ''
      or profiles.position ilike
        '%' || replace(
          replace(
            replace(btrim(position_query), E'\\', E'\\\\'),
            '%',
            E'\\%'
          ),
          '_',
          E'\\_'
        ) || '%'
        escape E'\\'
    )
    and (
      location_query is null
      or btrim(location_query) = ''
      or profiles.location ilike
        '%' || replace(
          replace(
            replace(btrim(location_query), E'\\', E'\\\\'),
            '%',
            E'\\%'
          ),
          '_',
          E'\\_'
        ) || '%'
        escape E'\\'
    )
  order by
    case
      when nullif(btrim(coalesce(profiles.position, '')), '') is null
        or nullif(btrim(coalesce(profiles.location, '')), '') is null
      then 1
      else 0
    end,
    nullif(btrim(coalesce(profiles.position, '')), '') nulls last,
    nullif(btrim(coalesce(profiles.location, '')), '') nulls last,
    profiles.display_name,
    profiles.id
  offset greatest(coalesce(page_offset, 0), 0)
  limit least(greatest(coalesce(page_limit, 1), 1), 50);
$$;

revoke all on function public.list_players(integer, integer, text, text) from public, anon;
grant execute on function public.list_players(integer, integer, text, text) to authenticated;
