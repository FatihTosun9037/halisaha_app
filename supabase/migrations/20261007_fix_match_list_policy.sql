-- Ana sayfa listesi bu kural yuzunden bos donuyordu.
-- matches politikasi match_invites okuyor, match_invites politikasi da matches okuyordu.

create or replace function public.is_invited_to_match(target_match uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from public.match_invites
      where match_invites.match_id = target_match
        and match_invites.invited_user_id = (select auth.uid())
    );
$$;

revoke all on function public.is_invited_to_match(uuid) from public, anon;
grant execute on function public.is_invited_to_match(uuid) to authenticated;

drop policy if exists "Authenticated users can read matches" on public.matches;
create policy "Authenticated users can read matches"
on public.matches for select to authenticated
using (
  audience = 'public'
  or organizer_id = (select auth.uid())
  or exists (
    select 1 from public.match_participants
    where match_participants.match_id = matches.id
      and match_participants.user_id = (select auth.uid())
  )
  or public.is_invited_to_match(id)
);
