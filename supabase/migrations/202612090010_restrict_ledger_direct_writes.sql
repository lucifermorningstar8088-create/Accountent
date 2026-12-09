-- Close direct-write paths that could create ledger records without posting RPCs.
-- SECURITY DEFINER posting functions remain the trusted write path.

drop policy if exists invoices_insert on public.invoices;
create policy invoices_insert on public.invoices for insert to authenticated
with check (
  status = 'DRAFT'
  and created_by = (select auth.uid())
  and public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])
);

drop policy if exists invoices_update on public.invoices;
create policy invoices_update on public.invoices for update to authenticated
using (
  status = 'DRAFT'
  and public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])
)
with check (
  status = 'DRAFT'
  and public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])
);

drop policy if exists invoice_lines_insert on public.invoice_lines;
create policy invoice_lines_insert on public.invoice_lines for insert to authenticated
with check (
  public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])
  and exists (
    select 1 from public.invoices i
    where i.id = invoice_id and i.business_id = invoice_lines.business_id and i.status = 'DRAFT'
  )
);

drop policy if exists invoice_lines_update on public.invoice_lines;
create policy invoice_lines_update on public.invoice_lines for update to authenticated
using (
  public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])
  and exists (
    select 1 from public.invoices i
    where i.id = invoice_id and i.business_id = business_id and i.status = 'DRAFT'
  )
)
with check (
  public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])
  and exists (
    select 1 from public.invoices i
    where i.id = invoice_id and i.business_id = business_id and i.status = 'DRAFT'
  )
);

drop policy if exists invoice_lines_delete on public.invoice_lines;
create policy invoice_lines_delete on public.invoice_lines for delete to authenticated
using (
  public.has_business_role(business_id, array['OWNER','ADMIN','STAFF']::public.business_role[])
  and exists (
    select 1 from public.invoices i
    where i.id = invoice_id and i.business_id = business_id and i.status = 'DRAFT'
  )
);

-- Payments, allocations, stock movements and journals are derived by posting RPCs.
-- Authenticated users retain SELECT access under existing tenant policies only.
drop policy if exists payments_insert on public.payments;
drop policy if exists payments_update on public.payments;
drop policy if exists payments_delete on public.payments;
drop policy if exists allocations_insert on public.payment_allocations;
drop policy if exists allocations_update on public.payment_allocations;
drop policy if exists allocations_delete on public.payment_allocations;
drop policy if exists stock_insert on public.stock_movements;
drop policy if exists stock_update on public.stock_movements;
drop policy if exists stock_delete on public.stock_movements;
drop policy if exists journals_insert on public.journal_entries;
drop policy if exists journals_update on public.journal_entries;
drop policy if exists journals_delete on public.journal_entries;
drop policy if exists journal_lines_insert on public.journal_lines;
drop policy if exists journal_lines_update on public.journal_lines;
drop policy if exists journal_lines_delete on public.journal_lines;
