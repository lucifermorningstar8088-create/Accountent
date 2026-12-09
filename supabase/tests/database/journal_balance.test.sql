begin;

create extension if not exists pgtap with schema extensions;
select plan(2);

insert into auth.users (id,aud,role,email,created_at,updated_at)
values ('11000000-0000-4000-8000-000000000011','authenticated','authenticated','journal-test@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id,owner_user_id,legal_name,state_code)
values ('21000000-0000-4000-8000-000000000011','11000000-0000-4000-8000-000000000011','Journal Test Business','24')
on conflict (id) do nothing;

select throws_ok(
  $$insert into public.journal_entries(id,business_id,source_type,source_id,entry_date,memo)
    values ('61000000-0000-4000-8000-000000000011',
            '21000000-0000-4000-8000-000000000011','TEST',
            '71000000-0000-4000-8000-000000000011',current_date,'Unbalanced test');
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    values ('21000000-0000-4000-8000-000000000011',
            '61000000-0000-4000-8000-000000000011','TEST-DR',100,0),
           ('21000000-0000-4000-8000-000000000011',
            '61000000-0000-4000-8000-000000000011','TEST-CR',0,90);
    set constraints all immediate$$,
  'P0001',
  'Posted journal entry is not balanced',
  'A journal posting with unequal debits and credits is rejected'
);

select throws_ok(
  $$insert into public.journal_entries(id,business_id,source_type,source_id,entry_date,memo)
    values ('61000000-0000-4000-8000-000000000012',
            '21000000-0000-4000-8000-000000000011','TEST',
            '71000000-0000-4000-8000-000000000012',current_date,'Empty test');
    set constraints all immediate$$,
  'P0001',
  'Posted journal entry must contain at least two lines',
  'A posted journal entry cannot be empty'
);

select * from finish();
rollback;
