-- Run in a NEW Supabase project only. First create the two users in Authentication > Users.
create table public.members (id uuid primary key references auth.users(id) on delete cascade, name text not null check (char_length(name) between 1 and 50));
create table public.items (id uuid primary key default gen_random_uuid(), kind text not null check(kind in ('hotel','spot')), created_by uuid not null references public.members(id), created_at timestamptz not null default now(), name text not null check(char_length(name) between 1 and 200), city text not null default '', address text not null default '', url text not null default '', map_url text not null default '', notes text not null default '', status text not null default 'pending' check(status in ('pending','shortlist','chosen','rejected')), station text not null default '', walk_minutes integer check(walk_minutes between 0 and 999), price_yen integer check(price_yen >= 0), price_twd integer check(price_twd>=0), walk_distance_m integer check(walk_distance_m>=0), walk_source text not null default 'unknown' check(walk_source in ('unknown','manual','route_duration','route_distance','straight_estimate')), station_verified boolean not null default false, category text not null default '', day date check(day between '2026-12-28' and '2026-12-31'), visit_time time);
create table public.reviews (item_id uuid references public.items(id) on delete cascade, user_id uuid references public.members(id), rating integer not null check(rating between 1 and 5), note text not null default '' check(char_length(note)<=2000), primary key(item_id,user_id));
create table public.comments (id uuid primary key default gen_random_uuid(), item_id uuid not null references public.items(id) on delete cascade, user_id uuid not null references public.members(id), body text not null check(char_length(body) between 1 and 2000), created_at timestamptz not null default now());
create function public.is_trip_member() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.members where id=(select auth.uid())) $$;
revoke all on function public.is_trip_member() from public; grant execute on function public.is_trip_member() to authenticated;
alter table public.members enable row level security; alter table public.items enable row level security; alter table public.reviews enable row level security; alter table public.comments enable row level security;
create policy member_read on public.members for select to authenticated using(public.is_trip_member());
create policy item_read on public.items for select to authenticated using(public.is_trip_member());
create policy item_insert on public.items for insert to authenticated with check(public.is_trip_member() and created_by=(select auth.uid()));
create policy item_update on public.items for update to authenticated using(public.is_trip_member()) with check(public.is_trip_member());
create policy item_delete on public.items for delete to authenticated using(public.is_trip_member() and created_by=(select auth.uid()));
create function public.preserve_item_owner() returns trigger language plpgsql set search_path='' as $$ begin if new.created_by is distinct from old.created_by or new.created_at is distinct from old.created_at then raise exception 'Cannot change proposal owner or creation time'; end if; return new; end; $$;
create trigger keep_item_owner before update on public.items for each row execute function public.preserve_item_owner();
create policy review_read on public.reviews for select to authenticated using(public.is_trip_member());
create policy review_insert on public.reviews for insert to authenticated with check(public.is_trip_member() and user_id=(select auth.uid()));
create policy review_update on public.reviews for update to authenticated using(public.is_trip_member() and user_id=(select auth.uid())) with check(public.is_trip_member() and user_id=(select auth.uid()));
create policy comment_read on public.comments for select to authenticated using(public.is_trip_member());
create policy comment_insert on public.comments for insert to authenticated with check(public.is_trip_member() and user_id=(select auth.uid()));
-- Explicit least-privilege grants
revoke all on public.members,public.items,public.reviews,public.comments from anon,authenticated;
grant select on public.members to authenticated;
grant select,insert,update,delete on public.items to authenticated;
grant select,insert,update on public.reviews to authenticated;
grant select,insert on public.comments to authenticated;
-- After creating two Auth users, run the following separately with REAL email addresses:
-- insert into public.members(id,name) select id,'我' from auth.users where email='YOUR_EMAIL';
-- insert into public.members(id,name) select id,'旅伴' from auth.users where email='FRIEND_EMAIL';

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
