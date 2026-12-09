-- Atomic payment posting with double-entry journal records.
-- Returns are intentionally excluded from invoice allocation until credit-note
-- settlement semantics and original-document linkage are modeled explicitly.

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
  v_journal_id uuid := gen_random_uuid();
  v_alloc jsonb;
  v_invoice_id uuid;
  v_amount bigint;
  v_allocated bigint := 0;
  v_unallocated bigint;
  v_invoice public.invoices%rowtype;
  v_party_kind public.party_kind;
  v_cash_account text;
begin
  if not public.has_business_role(
    p_business_id,
    array['OWNER','ADMIN','STAFF']::public.business_role[]
  ) then
    raise exception 'Not authorized';
  end if;

  if p_amount_paise<=0 or jsonb_typeof(p_allocations)<>'array' then
    raise exception 'Invalid payment amount or allocations';
  end if;

  select kind into v_party_kind
  from public.parties
  where id=p_party_id and business_id=p_business_id and active;

  if not found then
    raise exception 'Party does not belong to this business or is inactive';
  end if;

  if p_direction='RECEIVED' and v_party_kind not in ('CUSTOMER','BOTH') then
    raise exception 'Receipt requires a customer party';
  elsif p_direction='PAID' and v_party_kind not in ('SUPPLIER','BOTH') then
    raise exception 'Payment requires a supplier party';
  end if;

  v_cash_account := case p_method
    when 'CASH' then 'CASH'
    when 'UPI' then 'UPI_CLEARING'
    when 'BANK' then 'BANK'
    when 'CHEQUE' then 'CHEQUE_CLEARING'
    when 'CARD' then 'CARD_CLEARING'
    else 'OTHER_CLEARING'
  end;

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

    if v_amount<=0 then
      raise exception 'Allocation must be positive';
    end if;

    select * into v_invoice
    from public.invoices
    where id=v_invoice_id
      and business_id=p_business_id
      and party_id=p_party_id
    for update;

    if not found or v_invoice.status<>'POSTED' then
      raise exception 'Invoice is not posted or does not match this party';
    end if;

    if (p_direction='RECEIVED' and v_invoice.kind<>'SALE')
      or (p_direction='PAID' and v_invoice.kind<>'PURCHASE') then
      raise exception 'Only sale receipts and purchase payments can be allocated. Settle returns through a credit-note workflow.';
    end if;

    if v_invoice.paid_paise+v_amount>v_invoice.total_paise then
      raise exception 'Allocation exceeds outstanding balance';
    end if;

    insert into public.payment_allocations(
      business_id,payment_id,invoice_id,amount_paise
    ) values (p_business_id,v_id,v_invoice_id,v_amount);

    update public.invoices
    set paid_paise=paid_paise+v_amount
    where id=v_invoice_id and business_id=p_business_id;

    v_allocated:=v_allocated+v_amount;
  end loop;

  if v_allocated>p_amount_paise then
    raise exception 'Allocations exceed payment amount';
  end if;

  v_unallocated:=p_amount_paise-v_allocated;

  insert into public.journal_entries(
    id,business_id,source_type,source_id,entry_date,memo,status
  ) values (
    v_journal_id,p_business_id,'PAYMENT',v_id,p_payment_date,
    p_direction::text || ' ' || p_payment_number,'POSTED'
  );

  if p_direction='RECEIVED' then
    insert into public.journal_lines(
      business_id,journal_entry_id,account_code,debit_paise,credit_paise
    ) values (
      p_business_id,v_journal_id,v_cash_account,p_amount_paise,0
    );

    if v_allocated>0 then
      insert into public.journal_lines(
        business_id,journal_entry_id,account_code,debit_paise,credit_paise
      ) values (
        p_business_id,v_journal_id,'ACCOUNTS_RECEIVABLE',0,v_allocated
      );
    end if;

    if v_unallocated>0 then
      insert into public.journal_lines(
        business_id,journal_entry_id,account_code,debit_paise,credit_paise
      ) values (
        p_business_id,v_journal_id,'CUSTOMER_ADVANCES',0,v_unallocated
      );
    end if;
  else
    if v_allocated>0 then
      insert into public.journal_lines(
        business_id,journal_entry_id,account_code,debit_paise,credit_paise
      ) values (
        p_business_id,v_journal_id,'ACCOUNTS_PAYABLE',v_allocated,0
      );
    end if;

    if v_unallocated>0 then
      insert into public.journal_lines(
        business_id,journal_entry_id,account_code,debit_paise,credit_paise
      ) values (
        p_business_id,v_journal_id,'SUPPLIER_ADVANCES',v_unallocated,0
      );
    end if;

    insert into public.journal_lines(
      business_id,journal_entry_id,account_code,debit_paise,credit_paise
    ) values (
      p_business_id,v_journal_id,v_cash_account,0,p_amount_paise
    );
  end if;

  return v_id;
end;
$$;

revoke all on function public.post_payment(
  uuid,uuid,text,public.payment_direction,public.payment_method,bigint,date,jsonb,text,text
) from public;

grant execute on function public.post_payment(
  uuid,uuid,text,public.payment_direction,public.payment_method,bigint,date,jsonb,text,text
) to authenticated;
