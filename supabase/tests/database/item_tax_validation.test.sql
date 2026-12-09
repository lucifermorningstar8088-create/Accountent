begin;

create extension if not exists pgtap with schema extensions;
select plan(1);

insert into auth.users (id,aud,role,email,created_at,updated_at)
values ('11000000-0000-4000-8000-000000000001','authenticated','authenticated','tax-test@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id,owner_user_id,legal_name,state_code)
values ('21000000-0000-4000-8000-000000000001','11000000-0000-4000-8000-000000000001','Tax Test Business','24')
on conflict (id) do nothing;

insert into public.parties (id,business_id,kind,name)
values ('31000000-0000-4000-8000-000000000001','21000000-0000-4000-8000-000000000001','CUSTOMER','Test customer')
on conflict (id) do nothing;

insert into public.items (id,business_id,name,gst_rate_bps)
values ('41000000-0000-4000-8000-000000000001','21000000-0000-4000-8000-000000000001','GST 18% item',1800)
on conflict (id) do nothing;

insert into public.invoices (
  id,business_id,party_id,invoice_number,kind,status,invoice_date,
  subtotal_paise,discount_paise,tax_paise,total_paise,created_by
) values (
  '51000000-0000-4000-8000-000000000001',
  '21000000-0000-4000-8000-000000000001',
  '31000000-0000-4000-8000-000000000001',
  'TAX-TEST-1','SALE','DRAFT',current_date,1000,0,0,1000,
  '11000000-0000-4000-8000-000000000001'
)
on conflict (id) do nothing;

select throws_ok(
  $$insert into public.invoice_lines (
      business_id,invoice_id,item_id,description,quantity_milli,unit_code,
      unit_price_paise,discount_paise,gst_rate_bps,taxable_paise,
      cgst_paise,sgst_paise,igst_paise,line_total_paise
    ) values (
      '21000000-0000-4000-8000-000000000001',
      '51000000-0000-4000-8000-000000000001',
      '41000000-0000-4000-8000-000000000001',
      'Test line',1000,'PCS',1000,0,5000,1000,250,250,0,1500
    )$$,
  'P0001',
  'Invoice GST rate must match the catalog item GST rate',
  'Client-supplied GST rate cannot override catalog item GST'
);

select * from finish();
rollback;
