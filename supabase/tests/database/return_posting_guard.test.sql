begin;

create extension if not exists pgtap with schema extensions;
select plan(2);

insert into auth.users (id,aud,role,email,created_at,updated_at)
values ('11000000-0000-4000-8000-000000000031','authenticated','authenticated','return-guard@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id,owner_user_id,legal_name,state_code)
values ('21000000-0000-4000-8000-000000000031','11000000-0000-4000-8000-000000000031','Return Guard Business','24')
on conflict (id) do nothing;

insert into public.parties (id,business_id,kind,name)
values ('31000000-0000-4000-8000-000000000031','21000000-0000-4000-8000-000000000031','BOTH','Return guard party')
on conflict (id) do nothing;

set local role authenticated;
set local request.jwt.claim.sub = '11000000-0000-4000-8000-000000000031';
set local request.jwt.claim.role = 'authenticated';

select throws_ok(
  $$select public.post_invoice(
    '21000000-0000-4000-8000-000000000031',
    '31000000-0000-4000-8000-000000000031',
    'RET-GUARD-SALE','SALE_RETURN',current_date,null,'24',
    '[{"description":"Unsupported sale return","quantity_milli":1000,"unit_code":"PCS","unit_price_paise":1000,"discount_paise":0,"gst_rate_bps":0}]'::jsonb,
    'Guard test'
  )$$,
  'P0001',
  'Return posting is disabled until original-document linkage and credit settlement are implemented',
  'Sale return cannot post without source linkage and settlement'
);

select throws_ok(
  $$select public.post_invoice(
    '21000000-0000-4000-8000-000000000031',
    '31000000-0000-4000-8000-000000000031',
    'RET-GUARD-PURCHASE','PURCHASE_RETURN',current_date,null,'24',
    '[{"description":"Unsupported purchase return","quantity_milli":1000,"unit_code":"PCS","unit_price_paise":1000,"discount_paise":0,"gst_rate_bps":0}]'::jsonb,
    'Guard test'
  )$$,
  'P0001',
  'Return posting is disabled until original-document linkage and credit settlement are implemented',
  'Purchase return cannot post without source linkage and settlement'
);

select * from finish();
rollback;
