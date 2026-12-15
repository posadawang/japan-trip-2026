-- Run once in the existing Japan trip project; safe to rerun.
begin;
alter table public.members enable row level security;
revoke update on public.members from anon, authenticated;
grant update (name) on public.members to authenticated;
drop policy if exists member_update_own_name on public.members;
create policy member_update_own_name on public.members
 for update to authenticated
 using (id = (select auth.uid()) and public.is_trip_member())
 with check (id = (select auth.uid()) and public.is_trip_member() and char_length(btrim(name)) between 1 and 50);
commit;
notify pgrst, 'reload schema';
