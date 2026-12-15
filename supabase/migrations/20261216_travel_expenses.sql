-- Travel ledger migration: run in the existing Japan trip project.
-- Amounts are integer TWD; receipt images are compressed JPEGs, private under RLS.
begin;
create table if not exists public.expenses (
 id uuid primary key default gen_random_uuid(),
 created_by uuid not null references public.members(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 title text not null check(char_length(title) between 1 and 200),
 spent_on date not null,
 category text not null check(category in ('breakfast','lunch','dinner','snack','transport','entertainment','shopping','hotel','other','settlement')),
 payer_id uuid not null references public.members(id),
 partner_id uuid not null references public.members(id),
 split_mode text not null check(split_mode in ('equal','percent','custom','advance','settlement')),
 total_twd integer check(total_twd between 0 and 100000000),
 partner_twd integer not null check(partner_twd between 0 and 100000000),
 payer_percent numeric(5,2) check(payer_percent between 0 and 100),
 note text not null default '' check(char_length(note)<=2000),
 check(payer_id<>partner_id),
 check(total_twd is null or partner_twd<=total_twd),
 check(total_twd is not null or split_mode='advance'),
 check((category='settlement')=(split_mode='settlement')),
 check(split_mode<>'settlement' or (total_twd=partner_twd and partner_twd>0))
);
alter table public.expenses add column if not exists currency text not null default 'TWD' check(currency in ('TWD','JPY'));
alter table public.expenses add column if not exists fx_rate numeric(10,6) not null default 1 check(fx_rate>0 and fx_rate<=10);
alter table public.expenses add column if not exists original_total integer check(original_total between 0 and 100000000);
alter table public.expenses add column if not exists original_partner integer check(original_partner between 0 and 100000000);
update public.expenses set original_total=total_twd,original_partner=partner_twd where original_partner is null;
create table if not exists public.expense_receipts (
 expense_id uuid primary key references public.expenses(id) on delete cascade,
 photo text not null check(char_length(photo)<=750000 and photo like 'data:image/jpeg;base64,%')
);
alter table public.expenses enable row level security;
alter table public.expense_receipts enable row level security;
revoke all on public.expenses,public.expense_receipts from anon,authenticated;
grant select,insert,update,delete on public.expenses,public.expense_receipts to authenticated;
drop policy if exists expenses_read on public.expenses;
create policy expenses_read on public.expenses for select to authenticated using(public.is_trip_member());
drop policy if exists expenses_insert on public.expenses;
create policy expenses_insert on public.expenses for insert to authenticated with check(public.is_trip_member() and created_by=(select auth.uid()));
drop policy if exists expenses_update on public.expenses;
create policy expenses_update on public.expenses for update to authenticated using(public.is_trip_member()) with check(public.is_trip_member());
drop policy if exists expenses_delete on public.expenses;
create policy expenses_delete on public.expenses for delete to authenticated using(public.is_trip_member());
drop policy if exists receipt_access on public.expense_receipts;
create policy receipt_access on public.expense_receipts for all to authenticated using(public.is_trip_member()) with check(public.is_trip_member());
create or replace function public.expense_stamp() returns trigger language plpgsql set search_path='' as $$
begin
 if new.created_by is distinct from old.created_by or new.created_at is distinct from old.created_at then raise exception 'Expense creator cannot be changed'; end if;
 new.updated_at=now();return new;
end;$$;
drop trigger if exists expense_stamp on public.expenses;
create trigger expense_stamp before update on public.expenses for each row execute function public.expense_stamp();
-- Transactional save: shared edits use optimistic locking, receipt and amount commit together.
create or replace function public.save_trip_expense(p_row jsonb,p_photo text default null,p_remove_photo boolean default false,p_expected timestamptz default null)
returns uuid language plpgsql security invoker set search_path='' as $$
declare e public.expenses; saved uuid;
begin
 if not public.is_trip_member() then raise exception 'Not a trip member'; end if;
 e:=jsonb_populate_record(null::public.expenses,p_row);
 e.currency:=coalesce(e.currency,'TWD');
 e.fx_rate:=case when e.currency='TWD' then 1 else e.fx_rate end;
 if e.currency not in ('TWD','JPY') or e.fx_rate is null or e.fx_rate<=0 or e.fx_rate>10 then raise exception 'Invalid exchange rate'; end if;
 e.original_total:=case when p_row ? 'original_total' then e.original_total else e.total_twd end;
 e.original_partner:=coalesce(e.original_partner,e.partner_twd);
 if e.original_partner is null or e.original_partner<0 or e.original_partner>100000000 or (e.original_total is not null and (e.original_total<e.original_partner or e.original_total>100000000)) then raise exception 'Invalid original amount'; end if;
 e.total_twd:=round(e.original_total*e.fx_rate);
 e.partner_twd:=round(e.original_partner*e.fx_rate);
 if p_expected is null then
  insert into public.expenses(id,created_by,title,spent_on,category,payer_id,partner_id,split_mode,total_twd,partner_twd,payer_percent,note,currency,fx_rate,original_total,original_partner)
  values(e.id,auth.uid(),e.title,e.spent_on,e.category,e.payer_id,e.partner_id,e.split_mode,e.total_twd,e.partner_twd,e.payer_percent,coalesce(e.note,''),e.currency,e.fx_rate,e.original_total,e.original_partner) returning id into saved;
 else
  update public.expenses set title=e.title,spent_on=e.spent_on,category=e.category,payer_id=e.payer_id,partner_id=e.partner_id,split_mode=e.split_mode,total_twd=e.total_twd,partner_twd=e.partner_twd,payer_percent=e.payer_percent,note=coalesce(e.note,''),currency=e.currency,fx_rate=e.fx_rate,original_total=e.original_total,original_partner=e.original_partner where id=e.id and updated_at=p_expected returning id into saved;
  if saved is null then raise exception 'This expense has changed. Reopen it before editing.'; end if;
 end if;
 if p_remove_photo then delete from public.expense_receipts where expense_id=saved; end if;
 if p_photo is not null then insert into public.expense_receipts(expense_id,photo) values(saved,p_photo) on conflict(expense_id) do update set photo=excluded.photo; end if;
 return saved;
end;$$;
revoke all on function public.save_trip_expense(jsonb,text,boolean,timestamptz) from public,anon;
grant execute on function public.save_trip_expense(jsonb,text,boolean,timestamptz) to authenticated;
commit;
notify pgrst, 'reload schema';
