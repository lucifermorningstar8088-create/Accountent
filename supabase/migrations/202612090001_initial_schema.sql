-- Accountent initial Supabase schema
-- Apply with Supabase CLI migrations after reviewing in a development project.
-- Client apps must use the publishable/anon key plus authenticated sessions.
-- Never expose the service_role key to clients.

create extension if not exists pgcrypto;

create type public.business_role as enum ('OWNER', 'ADMIN', 'STAFF', 'READ_ONLY');
create type public.party_kind as enum ('CUSTOMER', 'SUPPLIER', 'BOTH');
create type public.item_kind as enum ('GOODS', 'SERVICE');
create type public.document_kind as enum ('SALE', 'PURCHASE', 'SALE_RETURN', 'PURCHASE_RETURN', 'QUOTE');
create type public.document_status as enum ('DRAFT', 'POSTED', 'VOID');
create type public.payment_direction as enum ('RECEIVED', 'PAID');
create type public.payment_method as enum ('CASH', 'UPI', 'BANK', 'CHEQUE', 'CARD', 'OTHER');
create type public.payment_status as enum ('POSTED', 'VOID');
create type public.sync_operation as enum ('UPSERT', 'TOMBSTONE');

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null references auth.users(id) on delete restrict,
  legal_name text not null check (length(trim(legal_name)) between 1 and 200),
  trade_name text,
  gstin text,
  state_code text not null check (state_code ~ '^[0-9]{2}$'),
  address jsonb not null default '{}'::jsonb,
  invoice_prefix text not null default 'INV',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.business_members (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.business_role not null default 'READ_ONLY',
  active boolean not null default true,
  created_at timestamptz not null default now(),
  primary key (business_id, user_id)
);

create table public.parties (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  kind public.party_kind not null,
  name text not null check (length(trim(name)) between 1 and 200),
  phone text,
  email text,
  gstin text,
  state_code text,
  opening_balance_paise bigint not null default 0,
  opening_balance_side text not null default 'DEBIT' check (opening_balance_side in ('DEBIT','CREDIT')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id)
);

create table public.items (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 200),
  kind public.item_kind not null default 'GOODS',
  hsn_sac text,
  unit_code text not null default 'PCS',
  sale_price_paise bigint not null default 0 check (sale_price_paise >= 0),
  purchase_price_paise bigint not null default 0 check (purchase_price_paise >= 0),
  gst_rate_bps integer not null default 0 check (gst_rate_bps between 0 and 10000),
  track_stock boolean not null default true,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, id)
);

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  party_id uuid not null,
  invoice_number text not null,
  kind public.document_kind not null,
  status public.document_status not null default 'DRAFT',
  invoice_date date not null,
  due_date date,
  place_of_supply_state_code text,
  subtotal_paise bigint not null check (subtotal_paise >= 0),
  discount_paise bigint not null default 0 check (discount_paise >= 0),
  tax_paise bigint not null check (tax_paise >= 0),
  total_paise bigint not null check (total_paise >= 0),
  paid_paise bigint not null default 0 check (paid_paise >= 0 and paid_paise <= total_paise),
  notes text,
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (business_id, kind, invoice_number),
  unique (business_id, id),
  foreign key (business_id, party_id) references public.parties(business_id, id) on delete restrict
);

create table public.invoice_lines (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  invoice_id uuid not null,
  item_id uuid,
  description text not null,
  quantity_milli bigint not null check (quantity_milli > 0),
  unit_code text not null,
  unit_price_paise bigint not null check (unit_price_paise >= 0),
  discount_paise bigint not null default 0 check (discount_paise >= 0),
  gst_rate_bps integer not null default 0 check (gst_rate_bps between 0 and 10000),
  taxable_paise bigint not null check (taxable_paise >= 0),
  cgst_paise bigint not null default 0 check (cgst_paise >= 0),
  sgst_paise bigint not null default 0 check (sgst_paise >= 0),
  igst_paise bigint not null default 0 check (igst_paise >= 0),
  line_total_paise bigint not null check (line_total_paise >= 0),
  foreign key (business_id, invoice_id) references public.invoices(business_id, id) on delete cascade,
  foreign key (business_id, item_id) references public.items(business_id, id) on delete restrict
);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  party_id uuid not null,
  payment_number text not null,
  direction public.payment_direction not null,
  method public.payment_method not null,
  amount_paise bigint not null check (amount_paise > 0),
  payment_date date not null,
  reference text,
  notes text,
  status public.payment_status not null default 'POSTED',
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  unique (business_id, payment_number),
  unique (business_id, id),
  foreign key (business_id, party_id) references public.parties(business_id, id) on delete restrict
);

create table public.payment_allocations (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  payment_id uuid not null,
  invoice_id uuid not null,
  amount_paise bigint not null check (amount_paise > 0),
  created_at timestamptz not null default now(),
  unique (payment_id, invoice_id),
  foreign key (business_id, payment_id) references public.payments(business_id, id) on delete restrict,
  foreign key (business_id, invoice_id) references public.invoices(business_id, id) on delete restrict
);

create table public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  item_id uuid not null,
  source_type text not null,
  source_id uuid not null,
  quantity_milli bigint not null check (quantity_milli <> 0),
  unit_cost_paise bigint not null default 0 check (unit_cost_paise >= 0),
  movement_date date not null,
  created_at timestamptz not null default now(),
  unique (business_id, source_type, source_id, item_id),
  foreign key (business_id, item_id) references public.items(business_id, id) on delete restrict
);

create table public.journal_entries (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  source_type text not null,
  source_id uuid not null,
  entry_date date not null,
  memo text,
  status text not null default 'POSTED' check (status in ('POSTED','REVERSED')),
  created_at timestamptz not null default now(),
  unique (business_id, source_type, source_id),
  unique (business_id, id)
);

create table public.journal_lines (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  journal_entry_id uuid not null,
  account_code text not null,
  debit_paise bigint not null default 0,
  credit_paise bigint not null default 0,
  check ((debit_paise > 0 and credit_paise = 0) or (credit_paise > 0 and debit_paise = 0)),
  foreign key (business_id, journal_entry_id) references public.journal_entries(business_id, id) on delete cascade
);

create table public.audit_events (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  actor_user_id uuid default auth.uid() references auth.users(id),
  entity_type text not null,
  entity_id uuid not null,
  action text not null,
  before_data jsonb,
  after_data jsonb,
  occurred_at timestamptz not null default now()
);

create table public.sync_outbox (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  entity_type text not null,
  entity_id uuid not null,
  operation public.sync_operation not null,
  payload jsonb not null,
  created_at timestamptz not null default now(),
  attempt_count integer not null default 0 check (attempt_count >= 0),
  last_error text,
  acknowledged_at timestamptz,
  unique (business_id, entity_type, entity_id, operation)
);

create index parties_business_name_idx on public.parties(business_id, lower(name));
create index items_business_name_idx on public.items(business_id, lower(name));
create index invoices_business_date_idx on public.invoices(business_id, invoice_date desc);
create index invoices_party_date_idx on public.invoices(business_id, party_id, invoice_date desc);
create index payments_business_date_idx on public.payments(business_id, payment_date desc);
create index payments_party_date_idx on public.payments(business_id, party_id, payment_date desc);
create index stock_item_date_idx on public.stock_movements(business_id, item_id, movement_date);
create index journal_business_date_idx on public.journal_entries(business_id, entry_date desc);
create index outbox_pending_idx on public.sync_outbox(business_id, created_at) where acknowledged_at is null;

create or replace function public.is_business_member(p_business_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.businesses b
    where b.id = p_business_id and b.owner_user_id = (select auth.uid())
  ) or exists (
    select 1 from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = (select auth.uid())
      and m.active
  );
$$;

create or replace function public.has_business_role(p_business_id uuid, p_roles public.business_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.businesses b
    where b.id = p_business_id and b.owner_user_id = (select auth.uid())
  ) or exists (
    select 1 from public.business_members m
    where m.business_id = p_business_id
      and m.user_id = (select auth.uid())
      and m.active
      and m.role = any(p_roles)
  );
$$;

revoke all on function public.is_business_member(uuid) from public;
revoke all on function public.has_business_role(uuid, public.business_role[]) from public;
grant execute on function public.is_business_member(uuid) to authenticated;
grant execute on function public.has_business_role(uuid, public.business_role[]) to authenticated;

alter table public.businesses enable row level security;
alter table public.business_members enable row level security;
alter table public.parties enable row level security;
alter table public.items enable row level security;
alter table public.invoices enable row level security;
alter table public.invoice_lines enable row level security;
alter table public.payments enable row level security;
alter table public.payment_allocations enable row level security;
alter table public.stock_movements enable row level security;
alter table public.journal_entries enable row level security;
alter table public.journal_lines enable row level security;
alter table public.audit_events enable row level security;
alter table public.sync_outbox enable row level security;

create policy businesses_select on public.businesses for select to authenticated
using (public.is_business_member(id));
create policy businesses_insert on public.businesses for insert to authenticated
with check (owner_user_id = (select auth.uid()));
create policy businesses_update on public.businesses for update to authenticated
using (public.has_business_role(id, array['OWNER','ADMIN']::public.business_role[]))
with check (public.has_business_role(id, array['OWNER','ADMIN']::public.business_role[]));

create policy members_select on public.business_members for select to authenticated
using (public.is_business_member(business_id));
create policy members_insert on public.business_members for insert to authenticated
with check (
  role <> 'OWNER' and
  public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[])
);
create policy members_update on public.business_members for update to authenticated
using (role <> 'OWNER' and public.has_business_role(business_id, array['OWNER']::public.business_role[]))
with check (role <> 'OWNER' and public.has_business_role(business_id, array['OWNER']::public.business_role[]));
create policy members_delete on public.business_members for delete to authenticated
using (role <> 'OWNER' and public.has_business_role(business_id, array['OWNER']::public.business_role[]));

-- Standard business-owned tables: members can read; owner/admin/staff can write.
create policy parties_select on public.parties for select to authenticated using (public.is_business_member(business_id));
create policy parties_insert on public.parties for insert to authenticated with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy parties_update on public.parties for update to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy parties_delete on public.parties for delete to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[]));

create policy items_select on public.items for select to authenticated using (public.is_business_member(business_id));
create policy items_insert on public.items for insert to authenticated with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy items_update on public.items for update to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy items_delete on public.items for delete to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[]));

create policy invoices_select on public.invoices for select to authenticated using (public.is_business_member(business_id));
create policy invoices_insert on public.invoices for insert to authenticated with check (created_by = (select auth.uid()) and public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy invoices_update on public.invoices for update to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy invoices_delete on public.invoices for delete to authenticated using (status = 'DRAFT' and public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[]));

create policy invoice_lines_select on public.invoice_lines for select to authenticated using (public.is_business_member(business_id));
create policy invoice_lines_insert on public.invoice_lines for insert to authenticated with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy invoice_lines_update on public.invoice_lines for update to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy invoice_lines_delete on public.invoice_lines for delete to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));

create policy payments_select on public.payments for select to authenticated using (public.is_business_member(business_id));
create policy payments_insert on public.payments for insert to authenticated with check (created_by = (select auth.uid()) and public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy payments_update on public.payments for update to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[]));
create policy payments_delete on public.payments for delete to authenticated using (status = 'VOID' and public.has_business_role(business_id, array['OWNER']::public.business_role[]));

create policy allocations_select on public.payment_allocations for select to authenticated using (public.is_business_member(business_id));
create policy allocations_insert on public.payment_allocations for insert to authenticated with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy allocations_update on public.payment_allocations for update to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[]));
create policy allocations_delete on public.payment_allocations for delete to authenticated using (public.has_business_role(business_id, array['OWNER']::public.business_role[]));

create policy stock_select on public.stock_movements for select to authenticated using (public.is_business_member(business_id));
create policy stock_insert on public.stock_movements for insert to authenticated with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy stock_update on public.stock_movements for update to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[]));
create policy stock_delete on public.stock_movements for delete to authenticated using (public.has_business_role(business_id, array['OWNER']::public.business_role[]));

create policy journals_select on public.journal_entries for select to authenticated using (public.is_business_member(business_id));
create policy journals_insert on public.journal_entries for insert to authenticated with check (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[]));
create policy journals_update on public.journal_entries for update to authenticated using (public.has_business_role(business_id, array['OWNER']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER']::public.business_role[]));
create policy journals_delete on public.journal_entries for delete to authenticated using (public.has_business_role(business_id, array['OWNER']::public.business_role[]));

create policy journal_lines_select on public.journal_lines for select to authenticated using (public.is_business_member(business_id));
create policy journal_lines_insert on public.journal_lines for insert to authenticated with check (public.has_business_role(business_id, array['OWNER','ADMIN']::public.business_role[]));
create policy journal_lines_update on public.journal_lines for update to authenticated using (public.has_business_role(business_id, array['OWNER']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER']::public.business_role[]));
create policy journal_lines_delete on public.journal_lines for delete to authenticated using (public.has_business_role(business_id, array['OWNER']::public.business_role[]));

create policy audit_select on public.audit_events for select to authenticated using (public.is_business_member(business_id));
create policy audit_insert on public.audit_events for insert to authenticated with check (public.is_business_member(business_id) and actor_user_id = (select auth.uid()));
create policy outbox_select on public.sync_outbox for select to authenticated using (public.is_business_member(business_id));
create policy outbox_insert on public.sync_outbox for insert to authenticated with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));
create policy outbox_update on public.sync_outbox for update to authenticated using (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])) with check (public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[]));

-- Tables are exposed through the API only to authenticated users; RLS still applies.
grant select, insert, update, delete on all tables in schema public to authenticated;


-- Keep timestamps server-generated and prevent edits to posted financial source records.
create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger businesses_set_updated_at before update on public.businesses
for each row execute function public.set_updated_at();
create trigger parties_set_updated_at before update on public.parties
for each row execute function public.set_updated_at();
create trigger items_set_updated_at before update on public.items
for each row execute function public.set_updated_at();
create trigger invoices_set_updated_at before update on public.invoices
for each row execute function public.set_updated_at();

create or replace function public.guard_posted_invoice()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if old.status = 'POSTED' then
    if new.status not in ('POSTED','VOID') then
      raise exception 'Posted invoice status transition is not allowed';
    end if;
    if new.status = 'POSTED' and
       (to_jsonb(new) - array['updated_at','paid_paise']) is distinct from (to_jsonb(old) - array['updated_at','paid_paise']) then
      raise exception 'Posted invoices are immutable; create a correction or reversal';
    end if;
    if new.status = 'VOID' and
       (to_jsonb(new) - array['status','updated_at']) is distinct from
       (to_jsonb(old) - array['status','updated_at']) then
      raise exception 'Void action cannot alter invoice financial data';
    end if;
  end if;
  return new;
end;
$$;

create trigger invoices_guard_posted before update on public.invoices
for each row execute function public.guard_posted_invoice();

create or replace function public.guard_invoice_line_parent()
returns trigger language plpgsql set search_path = ''
as $$
declare
  parent_status public.document_status;
begin
  if tg_op <> 'INSERT' then
    select status into parent_status from public.invoices where id=old.invoice_id;
    if parent_status is distinct from 'DRAFT' then
      raise exception 'Invoice lines cannot be changed after posting';
    end if;
  end if;
  if tg_op <> 'DELETE' then
    select status into parent_status from public.invoices where id=new.invoice_id;
    if parent_status not in ('DRAFT','POSTED') then
      raise exception 'Invoice line parent is invalid';
    end if;
  end if;
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$$;

create trigger invoice_lines_guard_parent
before insert or update or delete on public.invoice_lines
for each row execute function public.guard_invoice_line_parent();

create or replace function public.guard_posted_payment()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if old.status = 'POSTED' then
    if new.status not in ('POSTED','VOID') then
      raise exception 'Posted payment status transition is not allowed';
    end if;
    if new.status = 'POSTED' and
       (to_jsonb(new) - 'updated_at') is distinct from (to_jsonb(old) - 'updated_at') then
      raise exception 'Posted payments are immutable; create a correction or reversal';
    end if;
    if new.status = 'VOID' and
       (to_jsonb(new) - array['status']) is distinct from
       (to_jsonb(old) - array['status']) then
      raise exception 'Void action cannot alter payment data';
    end if;
  end if;
  return new;
end;
$$;

create trigger payments_guard_posted before update on public.payments
for each row execute function public.guard_posted_payment();

create or replace function public.guard_business_owner()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if new.owner_user_id is distinct from old.owner_user_id then
    raise exception 'Business owner transfer must use a dedicated verified workflow';
  end if;
  return new;
end;
$$;

create trigger businesses_guard_owner before update on public.businesses
for each row execute function public.guard_business_owner();
