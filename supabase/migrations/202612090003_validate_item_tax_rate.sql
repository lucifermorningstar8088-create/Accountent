-- Prevent a client from changing the GST rate on a catalog item during posting.
-- post_invoice calculates totals from its payload, so a mismatch raises and rolls
-- back the whole RPC before any posted invoice can persist.

create or replace function public.validate_invoice_line_item_tax()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item public.items%rowtype;
begin
  if new.item_id is null then
    return new;
  end if;

  select * into v_item
  from public.items
  where id = new.item_id
    and business_id = new.business_id
  for share;

  if not found then
    raise exception 'Catalog item does not belong to this business';
  end if;

  if not v_item.active then
    raise exception 'Inactive catalog items cannot be used on new invoices';
  end if;

  if new.gst_rate_bps is distinct from v_item.gst_rate_bps then
    raise exception 'Invoice GST rate must match the catalog item GST rate';
  end if;

  return new;
end;
$$;

revoke all on function public.validate_invoice_line_item_tax() from public;

create trigger invoice_lines_validate_item_tax
before insert on public.invoice_lines
for each row execute function public.validate_invoice_line_item_tax();
