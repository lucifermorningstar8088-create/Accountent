begin;

create extension if not exists pgtap with schema extensions;

select plan(8);

-- Seed isolated test identities and tenant data.
insert into auth.users (id, aud, role, email, created_at, updated_at)
values
  ('10000000-0000-4000-8000-000000000001','authenticated','authenticated','rls-a@example.test',now(),now()),
  ('10000000-0000-4000-8000-000000000002','authenticated','authenticated','rls-b@example.test',now(),now()),
  ('10000000-0000-4000-8000-000000000003','authenticated','authenticated','rls-c@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id, owner_user_id, legal_name, state_code)
values
  ('20000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','Tenant A','24'),
  ('20000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','Tenant B','24')
on conflict (id) do nothing;

insert into public.parties (id,business_id,kind,name)
values
  ('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','CUSTOMER','A customer'),
  ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','CUSTOMER','B customer')
on conflict (id) do nothing;

-- User A must see only their own tenant.
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
select is((select count(*)::integer from public.businesses),1,'User A sees only their own business');
select is((select count(*)::integer from public.parties),1,'User A sees only their own parties');
select is(
  (select count(*)::integer from public.parties where id='30000000-0000-4000-8000-000000000002'),
  0,
  'User A cannot read User B party'
);

-- A read-only member can read Tenant A but cannot write.
reset role;
insert into public.business_members (business_id,user_id,role,active)
values ('20000000-0000-4000-8000-000000000001',
        '10000000-0000-4000-8000-000000000002','READ_ONLY',true)
on conflict (business_id,user_id) do update set role='READ_ONLY',active=true;

set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
select is(
  (select count(*)::integer from public.businesses where id='20000000-0000-4000-8000-000000000001'),
  1,
  'Read-only member can read shared business'
);
select throws_ok(
  $$insert into public.parties (business_id,kind,name)
    values ('20000000-0000-4000-8000-000000000001','CUSTOMER','Unauthorized party')$$,
  '42501',null,'Read-only member cannot insert a party'
);

-- A third, unrelated identity cannot write to either tenant.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
select throws_ok(
  $$insert into public.parties (business_id,kind,name)
    values ('20000000-0000-4000-8000-000000000001','CUSTOMER','Cross-tenant party')$$,
  '42501',null,'Non-member cannot write into another tenant'
);
reset role;
select is(
  (select count(*)::integer from public.parties where business_id='20000000-0000-4000-8000-000000000001'),
  1,
  'Denied cross-tenant write leaves data unchanged'
);

reset role;
select ok((select relrowsecurity from pg_class where oid='public.parties'::regclass),'RLS is enabled on parties');

select * from finish();
rollback;
