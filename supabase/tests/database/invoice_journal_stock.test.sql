begin;

create extension if not exists pgtap with schema extensions;
select plan(4);

insert into auth.users (id,aud,role,email,created_at,updated_at)
values ('11000000-0000-4000-8000-000000000021','authenticated','authenticated','posting-test@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id,owner_user_id,legal_name,state_code)
values ('21000000-0000-4000-8000-000000000021','11000000-0000-4000-8000-000000000021','Posting Test Business','24')
on conflict (id) do nothing;

insert into public.parties (id,business_id,kind,name)
values ('31000000-0000-4000-8000-000000000021','21000000-0000-4000-8000-000000000021','CUSTOMER','Posting test customer')
on conflict (id) do nothing;

insert into public.items (id,business_id,name,kind,purchase_price_paise,sale_price_paise,gst_rate_bps,track_stock)
values ('41000000-0000-4000-8000-000000000021','21000000-0000-4000-8000-000000000021','Test stock item','GOODS',3000,5000,1800,true)
on conflict (id) do nothing;

set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000021';
set local request.jwt.claim.role = 'authenticated';

select public.post_invoice(
  '21000000-0000-4000-8000-000000000021',
  '31000000-0000-4000-8000-000000000021',
  'JST-1','SALE',current_date,null,'24',
  '[{"item_id":"41000000-0000-4000-8000-000000000021","description":"Test stock item","quantity_milli":2000,"unit_code":"PCS","unit_price_paise":5000,"discount_paise":0,"gst_rate_bps":1800}]'::jsonb,
  'Atomic posting test'
);

select is(
  (select sum(debit_paise)::bigint from public.journal_lines jl
   join public.journal_entries je on je.id=jl.journal_entry_id
   where je.source_type='INVOICE'
     and je.source_id=(select id from public.invoices where invoice_number='JST-1')),
  11800::bigint,
  'Sale journal debits equal the computed invoice total'
);

select is(
  (select sum(credit_paise)::bigint from public.journal_lines jl
   join public.journal_entries je on je.id=jl.journal_entry_id
   where je.source_type='INVOICE'
     and je.source_id=(select id from public.invoices where invoice_number='JST-1')),
  11800::bigint,
  'Sale journal credits equal the computed invoice total'
);

select is(
  (select quantity_milli from public.stock_movements
   where source_type='INVOICE'
     and source_id=(select id from public.invoices where invoice_number='JST-1')
     and item_id='41000000-0000-4000-8000-000000000021'),
  -2000::bigint,
  'Sale posting creates a negative stock movement'
);

select is(
  (select unit_cost_paise from public.stock_movements
   where source_type='INVOICE'
     and source_id=(select id from public.invoices where invoice_number='JST-1')
     and item_id='41000000-0000-4000-8000-000000000021'),
  3000::bigint,
  'Sale stock movement uses the purchase-cost snapshot'
);

select * from finish();
rollback;
