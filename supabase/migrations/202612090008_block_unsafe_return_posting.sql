-- Fail closed on return documents until the original invoice/line linkage,
-- historical cost and credit/refund settlement are implemented atomically.
-- The existing post_invoice() accepts SALE_RETURN/PURCHASE_RETURN without a
-- source invoice, which can create unsupported credits and stock movements.

create or replace function public.reject_unlinked_return_posting()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'POSTED' and new.kind in ('SALE_RETURN','PURCHASE_RETURN') then
    raise exception 'Return posting is disabled until original-document linkage and credit settlement are implemented';
  end if;
  return new;
end;
$$;

revoke all on function public.reject_unlinked_return_posting() from public;

drop trigger if exists invoices_reject_unlinked_returns on public.invoices;
create trigger invoices_reject_unlinked_returns
before insert or update of kind,status on public.invoices
for each row execute function public.reject_unlinked_return_posting();

comment on function public.reject_unlinked_return_posting() is
'Temporary fail-closed guard. Replace with validated return settlement posting before enabling return documents.';
