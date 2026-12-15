-- Preserve old JPY amounts; new daily prices are TWD.
begin;
alter table public.items add column if not exists price_twd integer check(price_twd>=0);
alter table public.items add column if not exists walk_distance_m integer check(walk_distance_m>=0);
alter table public.items add column if not exists walk_source text not null default 'unknown' check(walk_source in ('unknown','manual','route_duration','route_distance','straight_estimate'));
commit;
notify pgrst, 'reload schema';
