-- Add immutable per-line inventory cost snapshots and create journal + stock records
-- in the same transaction as invoice posting. No client writes are allowed.

alter table public.invoice_lines
  add column unit_cost_paise bigint not null default 0
  check (unit_cost_paise >= 0);

create or replace function public.post_invoice(
  p_business_id uuid,
  p_party_id uuid,
  p_invoice_number text,
  p_kind public.document_kind,
  p_invoice_date date,
  p_due_date date,
  p_place_of_supply_state_code text,
  p_lines jsonb,
  p_notes text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_journal_id uuid := gen_random_uuid();
  v_business_state text;
  v_subtotal bigint := 0;
  v_discount bigint := 0;
  v_tax bigint := 0;
  v_total bigint := 0;
  v_line jsonb;
  v_qty bigint;
  v_price bigint;
  v_disc bigint;
  v_rate integer;
  v_taxable bigint;
  v_cgst bigint;
  v_sgst bigint;
  v_igst bigint;
  v_line_tax bigint;
  v_line_total bigint;
  v_raw bigint;
  v_item uuid;
  v_item_row public.items%rowtype;
  v_cost bigint;
  v_move_sign bigint;
  v_debit bigint;
  v_credit bigint;
begin
  if not public.has_business_role(p_business_id,array['OWNER','ADMIN','STAFF']::public.business_role[]) then
    raise exception 'Not authorized';
  end if;
  if p_kind not in ('SALE','PURCHASE','SALE_RETURN','PURCHASE_RETURN') then
    raise exception 'Unsupported document kind';
  end if;
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines)=0 then
    raise exception 'At least one invoice line is required';
  end if;
  if not exists(select 1 from public.parties where id=p_party_id and business_id=p_business_id and active) then
    raise exception 'Party does not belong to this business or is inactive';
  end if;
  select state_code into v_business_state from public.businesses where id=p_business_id;
  if v_business_state is null then
    raise exception 'Business not found';
  end if;

  -- Pass one: validate and calculate totals before creating any records.
  for v_line in select value from jsonb_array_elements(p_lines)
  loop
    v_qty := (v_line->>'quantity_milli')::bigint;
    v_price := (v_line->>'unit_price_paise')::bigint;
    v_disc := coalesce((v_line->>'discount_paise')::bigint,0);
    v_rate := coalesce((v_line->>'gst_rate_bps')::integer,0);
    if v_qty<=0 or v_price<0 or v_disc<0 or v_rate<0 or v_rate>10000 then
      raise exception 'Invalid invoice line values';
    end if;
    v_raw := floor((v_qty::numeric*v_price+500)/1000)::bigint;
    if v_disc>v_raw then raise exception 'Discount exceeds line amount'; end if;
    v_taxable := v_raw-v_disc;
    if p_place_of_supply_state_code=v_business_state then
      v_cgst := floor(v_taxable::numeric*v_rate/20000)::bigint;
      v_sgst := floor(v_taxable::numeric*v_rate/20000)::bigint;
      v_igst := 0;
    else
      v_cgst:=0; v_sgst:=0;
      v_igst:=floor(v_taxable::numeric*v_rate/10000)::bigint;
    end if;
    v_line_tax:=v_cgst+v_sgst+v_igst;
    v_subtotal:=v_subtotal+v_raw;
    v_discount:=v_discount+v_disc;
    v_tax:=v_tax+v_line_tax;
    v_total:=v_total+v_taxable+v_line_tax;
  end loop;

  if v_total<=0 then
    raise exception 'Posted invoice total must be greater than zero';
  end if;

  insert into public.invoices(
    id,business_id,party_id,invoice_number,kind,status,invoice_date,due_date,
    place_of_supply_state_code,subtotal_paise,discount_paise,tax_paise,total_paise,
    notes,created_by
  ) values (
    v_id,p_business_id,p_party_id,p_invoice_number,p_kind,'POSTED',p_invoice_date,
    p_due_date,p_place_of_supply_state_code,v_subtotal,v_discount,v_tax,v_total,
    p_notes,(select auth.uid())
  );

  -- Persist line calculations and cost snapshots. Catalog row locking ensures the
  -- item price/tax/stock flags cannot change while this posting reads them.
  for v_line in select value from jsonb_array_elements(p_lines)
  loop
    v_qty := (v_line->>'quantity_milli')::bigint;
    v_price := (v_line->>'unit_price_paise')::bigint;
    v_disc := coalesce((v_line->>'discount_paise')::bigint,0);
    v_rate := coalesce((v_line->>'gst_rate_bps')::integer,0);
    v_raw := floor((v_qty::numeric*v_price+500)/1000)::bigint;
    v_taxable := v_raw-v_disc;
    if p_place_of_supply_state_code=v_business_state then
      v_cgst:=floor(v_taxable::numeric*v_rate/20000)::bigint;
      v_sgst:=floor(v_taxable::numeric*v_rate/20000)::bigint;
      v_igst:=0;
    else
      v_cgst:=0; v_sgst:=0;
      v_igst:=floor(v_taxable::numeric*v_rate/10000)::bigint;
    end if;
    v_line_tax:=v_cgst+v_sgst+v_igst;
    v_line_total:=v_taxable+v_line_tax;
    v_item:=nullif(v_line->>'item_id','')::uuid;
    v_cost:=0;

    if v_item is not null then
      select * into v_item_row
      from public.items
      where id=v_item and business_id=p_business_id
      for share;
      if not found then
        raise exception 'Item does not belong to this business';
      end if;
      if not v_item_row.active then
        raise exception 'Inactive catalog items cannot be used on new invoices';
      end if;
      if v_item_row.gst_rate_bps is distinct from v_rate then
        raise exception 'Invoice GST rate must match the catalog item GST rate';
      end if;

      if v_item_row.kind='GOODS' and v_item_row.track_stock then
        if p_kind in ('SALE','SALE_RETURN') then
          v_cost:=v_item_row.purchase_price_paise;
        else
          v_cost:=v_price;
        end if;
      end if;
    end if;

    insert into public.invoice_lines(
      business_id,invoice_id,item_id,description,quantity_milli,unit_code,
      unit_price_paise,discount_paise,gst_rate_bps,taxable_paise,cgst_paise,
      sgst_paise,igst_paise,line_total_paise,unit_cost_paise
    ) values (
      p_business_id,v_id,v_item,coalesce(nullif(trim(v_line->>'description'),''),'Item'),
      v_qty,coalesce(nullif(v_line->>'unit_code',''),'PCS'),v_price,v_disc,
      v_rate,v_taxable,v_cgst,v_sgst,v_igst,v_line_total,v_cost
    );
  end loop;

  -- Create balanced double-entry journal lines. Account codes are stable internal
  -- codes; the chart-of-accounts mapping/UI can be added separately.
  insert into public.journal_entries(
    id,business_id,source_type,source_id,entry_date,memo,status
  ) values (
    v_journal_id,p_business_id,'INVOICE',v_id,p_invoice_date,
    p_kind::text || ' ' || p_invoice_number,'POSTED'
  );

  if p_kind='SALE' then
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    values (p_business_id,v_journal_id,'ACCOUNTS_RECEIVABLE',v_total,0);
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'SALES_REVENUE',0,sum(taxable_paise)
    from public.invoice_lines where invoice_id=v_id having sum(taxable_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'OUTPUT_CGST',0,sum(cgst_paise)
    from public.invoice_lines where invoice_id=v_id having sum(cgst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'OUTPUT_SGST',0,sum(sgst_paise)
    from public.invoice_lines where invoice_id=v_id having sum(sgst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'OUTPUT_IGST',0,sum(igst_paise)
    from public.invoice_lines where invoice_id=v_id having sum(igst_paise)>0;
  elsif p_kind='PURCHASE' then
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'PURCHASE_EXPENSE',sum(taxable_paise),0
    from public.invoice_lines where invoice_id=v_id having sum(taxable_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'INPUT_CGST',sum(cgst_paise),0
    from public.invoice_lines where invoice_id=v_id having sum(cgst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'INPUT_SGST',sum(sgst_paise),0
    from public.invoice_lines where invoice_id=v_id having sum(sgst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'INPUT_IGST',sum(igst_paise),0
    from public.invoice_lines where invoice_id=v_id having sum(igst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    values (p_business_id,v_journal_id,'ACCOUNTS_PAYABLE',0,v_total);
  elsif p_kind='SALE_RETURN' then
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'SALES_RETURNS',sum(taxable_paise),0
    from public.invoice_lines where invoice_id=v_id having sum(taxable_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'OUTPUT_CGST',sum(cgst_paise),0
    from public.invoice_lines where invoice_id=v_id having sum(cgst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'OUTPUT_SGST',sum(sgst_paise),0
    from public.invoice_lines where invoice_id=v_id having sum(sgst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'OUTPUT_IGST',sum(igst_paise),0
    from public.invoice_lines where invoice_id=v_id having sum(igst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    values (p_business_id,v_journal_id,'ACCOUNTS_RECEIVABLE',0,v_total);
  else -- PURCHASE_RETURN
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    values (p_business_id,v_journal_id,'ACCOUNTS_PAYABLE',v_total,0);
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'PURCHASE_RETURNS',0,sum(taxable_paise)
    from public.invoice_lines where invoice_id=v_id having sum(taxable_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'INPUT_CGST',0,sum(cgst_paise)
    from public.invoice_lines where invoice_id=v_id having sum(cgst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'INPUT_SGST',0,sum(sgst_paise)
    from public.invoice_lines where invoice_id=v_id having sum(sgst_paise)>0;
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    select p_business_id,v_journal_id,'INPUT_IGST',0,sum(igst_paise)
    from public.invoice_lines where invoice_id=v_id having sum(igst_paise)>0;
  end if;

  -- One movement per invoice/item (the table's unique key requires aggregation).
  -- Sales and purchase returns reduce stock; purchases and sales returns add it.
  v_move_sign:=case when p_kind in ('SALE','PURCHASE_RETURN') then -1 else 1 end;
  insert into public.stock_movements(
    business_id,item_id,source_type,source_id,quantity_milli,unit_cost_paise,movement_date
  )
  select p_business_id,il.item_id,'INVOICE',v_id,
         sum(il.quantity_milli)*v_move_sign,
         case when sum(il.quantity_milli)>0
              then round(sum(il.quantity_milli::numeric*il.unit_cost_paise)/sum(il.quantity_milli))::bigint
              else 0 end,
         p_invoice_date
  from public.invoice_lines il
  join public.items i on i.id=il.item_id and i.business_id=il.business_id
  where il.invoice_id=v_id and i.kind='GOODS' and i.track_stock
  group by il.item_id
  having sum(il.quantity_milli)>0;

  return v_id;
end;
$$;

revoke all on function public.post_invoice(uuid,uuid,text,public.document_kind,date,date,text,jsonb,text) from public;
grant execute on function public.post_invoice(uuid,uuid,text,public.document_kind,date,date,text,jsonb,text) to authenticated;
