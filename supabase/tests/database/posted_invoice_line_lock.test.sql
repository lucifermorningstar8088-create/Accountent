begin;

create extension if not exists pgtap with schema extensions;
select plan(1);

insert into auth.users (id,aud,role,email,created_at,updated_at)
values ('11000000-0000-4000-8000-000000000041','authenticated','authenticated','line-lock@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id,owner_user_id,legal_name,state_code)
values ('21000000-0000-4000-8000-000000000041','11000000-0000-4000-8000-000000000041','Line Lock Business','24')
on conflict (id) do nothing;

insert into public.parties (id,business_id,kind,name)
values ('31000000-0000-4000-8000-000000000041','21000000-0000-4000-8000-000000000041','CUSTOMER','Line lock customer')
on conflict (id) do nothing;

insert into public.items (id,business_id,name,kind,purchase_price_paise,sale_price_paise,gst_rate_bps,track_stock)
values ('41000000-0000-4000-8000-000000000041','21000000-0000-4000-8000-000000000041','Line lock item','GOODS',1000,2000,0,true)
on conflict (id) do nothing;

set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000041';
set local request.jwt.claim.role = 'authenticated';

select public.post_invoice(
  '21000000-0000-4000-8000-000000000041',
  '31000000-0000-4000-8000-000000000041',
  'LINE-LOCK-1','SALE',current_date,null,'24',
  '[{"item_id":"41000000-0000-4000-8000-000000000041","description":"Line lock item","quantity_milli":1000,"unit_code":"PCS","unit_price_paise":2000,"discount_paise":0,"gst_rate_bps":0}]'::jsonb,
  'Posted line immutability test'
);

select throws_ok(
  $$insert into public.invoice_lines(
      business_id,invoice_id,item_id,description,quantity_milli,unit_code,
      unit_price_paise,discount_paise,gst_rate_bps,taxable_paise,
      cgst_paise,sgst_paise,igst_paise,line_total_paise,unit_cost_paise
    )
    select business_id,id,'41000000-0000-4000-8000-000000000041',
      'Injected line',1000,'PCS',10000,0,0,10000,0,0,0,10000,1000
    from public.invoices where invoice_number='LINE-LOCK-1'$$,
  'P0001',
  'Invoice lines cannot be added after posting',
  'Cannot inject extra invoice line after journal posting'
);

select * from finish();
rollback;
