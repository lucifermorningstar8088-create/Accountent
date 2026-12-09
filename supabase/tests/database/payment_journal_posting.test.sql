begin;

create extension if not exists pgtap with schema extensions;
select plan(6);

insert into auth.users (id,aud,role,email,created_at,updated_at)
values ('11000000-0000-4000-8000-000000000031','authenticated','authenticated','payment-posting@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id,owner_user_id,legal_name,state_code)
values ('21000000-0000-4000-8000-000000000031','11000000-0000-4000-8000-000000000031','Payment Posting Business','24')
on conflict (id) do nothing;

insert into public.parties (id,business_id,kind,name)
values ('31000000-0000-4000-8000-000000000031','21000000-0000-4000-8000-000000000031','CUSTOMER','Payment test customer')
on conflict (id) do nothing;

set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000031';
set local request.jwt.claim.role = 'authenticated';

select public.post_invoice(
  '21000000-0000-4000-8000-000000000031',
  '31000000-0000-4000-8000-000000000031',
  'PAY-INV-1','SALE',current_date,null,'24',
  '[{"description":"Test service","quantity_milli":1000,"unit_code":"PCS","unit_price_paise":10000,"discount_paise":0,"gst_rate_bps":1800}]'::jsonb,
  'Payment posting test'
);

select public.post_payment(
  '21000000-0000-4000-8000-000000000031',
  '31000000-0000-4000-8000-000000000031',
  'PAY-REC-1','RECEIVED','UPI',5000,current_date,
  jsonb_build_array(jsonb_build_object(
    'invoice_id',(select id::text from public.invoices where invoice_number='PAY-INV-1'),
    'amount_paise',4000
  )),
  'UPI ref','Partial receipt with advance'
);

select is(
  public.post_payment(
    '21000000-0000-4000-8000-000000000031',
    '31000000-0000-4000-8000-000000000031',
    'PAY-REC-1','RECEIVED','UPI',5000,current_date,
    jsonb_build_array(jsonb_build_object(
      'invoice_id',(select id::text from public.invoices where invoice_number='PAY-INV-1'),
      'amount_paise',4000
    )),
    'UPI ref','Partial receipt with advance'
  ),
  (select id from public.payments where payment_number='PAY-REC-1'),
  'Exact retry returns the original payment without duplicate posting'
);

select is(
  (select sum(debit_paise)::bigint from public.journal_lines jl
   join public.journal_entries je on je.id=jl.journal_entry_id
   where je.source_type='PAYMENT'
     and je.source_id=(select id from public.payments where payment_number='PAY-REC-1')),
  5000::bigint,
  'Receipt journal debits the full received amount'
);

select is(
  (select sum(credit_paise)::bigint from public.journal_lines jl
   join public.journal_entries je on je.id=jl.journal_entry_id
   where je.source_type='PAYMENT'
     and je.source_id=(select id from public.payments where payment_number='PAY-REC-1')),
  5000::bigint,
  'Receipt journal credits balance the receipt'
);

select is(
  (select credit_paise from public.journal_lines jl
   join public.journal_entries je on je.id=jl.journal_entry_id
   where je.source_type='PAYMENT'
     and je.source_id=(select id from public.payments where payment_number='PAY-REC-1')
     and jl.account_code='ACCOUNTS_RECEIVABLE'),
  4000::bigint,
  'Allocated receipt reduces accounts receivable'
);

select is(
  (select credit_paise from public.journal_lines jl
   join public.journal_entries je on je.id=jl.journal_entry_id
   where je.source_type='PAYMENT'
     and je.source_id=(select id from public.payments where payment_number='PAY-REC-1')
     and jl.account_code='CUSTOMER_ADVANCES'),
  1000::bigint,
  'Unallocated receipt is recorded as customer advance'
);

select is(
  (select paid_paise from public.invoices where invoice_number='PAY-INV-1'),
  4000::bigint,
  'Invoice paid balance updates atomically with payment allocation'
);

select * from finish();
rollback;
