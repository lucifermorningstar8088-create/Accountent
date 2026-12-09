-- Prevent adding invoice lines after the invoice's posting journal exists.
-- post_invoice() inserts its lines before it creates the journal, so this preserves
-- the atomic posting path while blocking post-posting line tampering.

create or replace function public.guard_invoice_line_parent()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  parent_status public.document_status;
  parent_invoice_id uuid;
begin
  if tg_op <> 'INSERT' then
    select status into parent_status
      from public.invoices where id=old.invoice_id;
    if parent_status is distinct from 'DRAFT' then
      raise exception 'Invoice lines cannot be changed after posting';
    end if;
  end if;

  if tg_op <> 'DELETE' then
    select status into parent_status
      from public.invoices where id=new.invoice_id;
    if parent_status not in ('DRAFT','POSTED') then
      raise exception 'Invoice line parent is invalid';
    end if;

    if parent_status='POSTED' and exists (
      select 1 from public.journal_entries
      where source_type='INVOICE' and source_id=new.invoice_id
    ) then
      raise exception 'Invoice lines cannot be added after posting';
    end if;
  end if;

  if tg_op='DELETE' then return old; end if;
  return new;
end;
$$;
