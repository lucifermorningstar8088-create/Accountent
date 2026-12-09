-- Atomic financial posting RPCs.
-- These functions calculate invoice totals server-side and create posted documents
-- in one transaction. Client apps must not directly mutate posted records.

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
  if not exists(select 1 from public.parties where id=p_party_id and business_id=p_business_id) then
    raise exception 'Party does not belong to this business';
  end if;
  select state_code into v_business_state from public.businesses where id=p_business_id;

  -- Pass one: calculate all totals before creating the parent invoice.
  for v_line in select value from jsonb_array_elements(p_lines)
  loop
    v_qty := (v_line->>'quantity_milli')::bigint;
    v_price := (v_line->>'unit_price_paise')::bigint;
    v_disc := coalesce((v_line->>'discount_paise')::bigint,0);
    v_rate := coalesce((v_line->>'gst_rate_bps')::integer,0);
    if v_qty<=0 or v_price<0 or v_disc<0 or v_rate<0 or v_rate>10000 then
      raise exception 'Invalid invoice line values';
    end if;
    v_raw := ((v_qty::numeric*v_price+500)/1000)::bigint;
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

  insert into public.invoices(
    id,business_id,party_id,invoice_number,kind,status,invoice_date,due_date,
    place_of_supply_state_code,subtotal_paise,discount_paise,tax_paise,total_paise,
    notes,created_by
  ) values (
    v_id,p_business_id,p_party_id,p_invoice_number,p_kind,'POSTED',p_invoice_date,
    p_due_date,p_place_of_supply_state_code,v_subtotal,v_discount,v_tax,v_total,
    p_notes,(select auth.uid())
  );

  -- Pass two: persist lines under the now-existing parent.
  for v_line in select value from jsonb_array_elements(p_lines)
  loop
    v_qty := (v_line->>'quantity_milli')::bigint;
    v_price := (v_line->>'unit_price_paise')::bigint;
    v_disc := coalesce((v_line->>'discount_paise')::bigint,0);
    v_rate := coalesce((v_line->>'gst_rate_bps')::integer,0);
    v_raw := ((v_qty::numeric*v_price+500)/1000)::bigint;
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
    if v_item is not null and not exists(select 1 from public.items where id=v_item and business_id=p_business_id) then
      raise exception 'Item does not belong to this business';
    end if;
    insert into public.invoice_lines(
      business_id,invoice_id,item_id,description,quantity_milli,unit_code,
      unit_price_paise,discount_paise,gst_rate_bps,taxable_paise,cgst_paise,
      sgst_paise,igst_paise,line_total_paise
    ) values (
      p_business_id,v_id,v_item,coalesce(nullif(trim(v_line->>'description'),''),'Item'),
      v_qty,coalesce(nullif(v_line->>'unit_code',''),'PCS'),v_price,v_disc,
      v_rate,v_taxable,v_cgst,v_sgst,v_igst,v_line_total
    );
  end loop;
  return v_id;
end;
$$;

create or replace function public.post_payment(
  p_business_id uuid,
  p_party_id uuid,
  p_payment_number text,
  p_direction public.payment_direction,
  p_method public.payment_method,
  p_amount_paise bigint,
  p_payment_date date,
  p_allocations jsonb,
  p_reference text default null,
  p_notes text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_alloc jsonb;
  v_invoice_id uuid;
  v_amount bigint;
  v_sum bigint := 0;
  v_invoice public.invoices%rowtype;
begin
  if not public.has_business_role(p_business_id,array['OWNER','ADMIN','STAFF']::public.business_role[]) then
    raise exception 'Not authorized';
  end if;
  if p_amount_paise<=0 or jsonb_typeof(p_allocations)<>'array' then
    raise exception 'Invalid payment amount or allocations';
  end if;
  if not exists(select 1 from public.parties where id=p_party_id and business_id=p_business_id) then
    raise exception 'Party does not belong to this business';
  end if;

  insert into public.payments(
    id,business_id,party_id,payment_number,direction,method,amount_paise,
    payment_date,reference,notes,status,created_by
  ) values (
    v_id,p_business_id,p_party_id,p_payment_number,p_direction,p_method,
    p_amount_paise,p_payment_date,p_reference,p_notes,'POSTED',(select auth.uid())
  );

  for v_alloc in select value from jsonb_array_elements(p_allocations)
  loop
    v_invoice_id:=(v_alloc->>'invoice_id')::uuid;
    v_amount:=(v_alloc->>'amount_paise')::bigint;
    if v_amount<=0 then raise exception 'Allocation must be positive'; end if;
    select * into v_invoice from public.invoices
      where id=v_invoice_id and business_id=p_business_id and party_id=p_party_id
      for update;
    if not found or v_invoice.status<>'POSTED' then
      raise exception 'Invoice is not posted or does not match this party';
    end if;
    if (p_direction='RECEIVED' and v_invoice.kind not in ('SALE','SALE_RETURN'))
      or (p_direction='PAID' and v_invoice.kind not in ('PURCHASE','PURCHASE_RETURN')) then
      raise exception 'Payment direction does not match invoice';
    end if;
    if v_invoice.paid_paise+v_amount>v_invoice.total_paise then
      raise exception 'Allocation exceeds outstanding balance';
    end if;
    insert into public.payment_allocations(business_id,payment_id,invoice_id,amount_paise)
      values(p_business_id,v_id,v_invoice_id,v_amount);
    update public.invoices set paid_paise=paid_paise+v_amount
      where id=v_invoice_id and business_id=p_business_id;
    v_sum:=v_sum+v_amount;
  end loop;
  if v_sum>p_amount_paise then raise exception 'Allocations exceed payment amount'; end if;
  return v_id;
end;
$$;

-- Posted invoice totals are not directly writable by app clients. Payment RPC
-- runs as a controlled definer function and is the only path updating paid_paise.
revoke insert, update on public.invoices from authenticated;
grant select, delete on public.invoices to authenticated;
revoke insert, update, delete on public.invoice_lines from authenticated;
grant select on public.invoice_lines to authenticated;
revoke all on function public.post_invoice(uuid,uuid,text,public.document_kind,date,date,text,jsonb,text) from public;
revoke all on function public.post_payment(uuid,uuid,text,public.payment_direction,public.payment_method,bigint,date,jsonb,text,text) from public;
grant execute on function public.post_invoice(uuid,uuid,text,public.document_kind,date,date,text,jsonb,text) to authenticated;
grant execute on function public.post_payment(uuid,uuid,text,public.payment_direction,public.payment_method,bigint,date,jsonb,text,text) to authenticated;
