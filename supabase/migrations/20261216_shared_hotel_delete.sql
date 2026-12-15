-- Allow either authorized trip member to delete a hotel. Keep scenic spot deletion limited to its creator.
begin;
drop policy if exists item_delete on public.items;
create policy item_delete on public.items for delete to authenticated
using (public.is_trip_member() and (kind = 'hotel' or created_by = (select auth.uid())));
commit;
