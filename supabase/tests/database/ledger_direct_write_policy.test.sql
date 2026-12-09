begin;
create extension if not exists pgtap with schema extensions;
select plan(3);

insert into auth.users (id,aud,role,email,created_at,updated_at)
values ('11000000-0000-4000-8000-000000000041','authenticated','authenticated','ledger-policy@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id,owner_user_id,legal_name,state_code)
values ('21000000-0000-4000-8000-000000000041','11000000-0000-4000-8000-000000000041','Ledger Policy Business','24')
on conflict (id) do nothing;

insert into public.parties (id,business_id,kind,name)
values ('31000000-0000-4000-8000-000000000041','21000000-0000-4000-8000-000000000041','CUSTOMER','Policy test customer')
on conflict (id) do nothing;

set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000041';
set local request.jwt.claim.role = 'authenticated';

select throws_ok(
  $$insert into public.invoices
    (business_id,party_id,invoice_number,kind,status,invoice_date,subtotal_paise,tax_paise,total_paise,created_by)
    values ('21000000-0000-4000-8000-000000000041','31000000-0000-4000-8000-000000000041',
    'FORGED-POSTED','SALE','POSTED',current_date,100,0,100,'11000000-0000-4000-8000-000000000041')$$,
  '42501', null,
  'Authenticated client cannot insert a posted invoice directly'
);

select throws_ok(
  $$insert into public.payments
    (business_id,party_id,payment_number,direction,method,amount_paise,payment_date,created_by)
    values ('21000000-0000-4000-8000-000000000041','31000000-0000-4000-8000-000000000041',
    'FORGED-PAYMENT','RECEIVED','CASH',100,current_date,'11000000-0000-4000-8000-000000000041')$$,
  '42501', null,
  'Authenticated client cannot insert a payment outside post_payment'
);

select throws_ok(
  $$insert into public.journal_entries
    (business_id,source_type,source_id,entry_date,memo)
    values ('21000000-0000-4000-8000-000000000041','MANUAL','41000000-0000-4000-8000-000000000041',current_date,'Forged journal')$$,
  '42501', null,
  'Authenticated client cannot insert journal entries directly'
);

select * from finish();
rollback;
