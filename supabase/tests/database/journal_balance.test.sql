begin;

create extension if not exists pgtap with schema extensions;
select plan(2);

insert into auth.users (id,aud,role,email,created_at,updated_at)
values ('11000000-0000-4000-8000-000000000011','authenticated','authenticated','journal-test@example.test',now(),now())
on conflict (id) do nothing;

insert into public.businesses (id,owner_user_id,legal_name,state_code)
values ('21000000-0000-4000-8000-000000000011','11000000-0000-4000-8000-000000000011','Journal Test Business','24')
on conflict (id) do nothing;

create or replace function public._pgtap_try_journal(p_with_lines boolean, p_balanced boolean)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_entry uuid := case when p_with_lines
    then '61000000-0000-4000-8000-000000000011'::uuid
    else '61000000-0000-4000-8000-000000000012'::uuid end;
  v_source uuid := case when p_with_lines
    then '71000000-0000-4000-8000-000000000011'::uuid
    else '71000000-0000-4000-8000-000000000012'::uuid end;
begin
  insert into public.journal_entries(id,business_id,source_type,source_id,entry_date,memo)
  values (v_entry,'21000000-0000-4000-8000-000000000011','TEST',v_source,current_date,'pgTAP journal guard');

  if p_with_lines then
    insert into public.journal_lines(business_id,journal_entry_id,account_code,debit_paise,credit_paise)
    values ('21000000-0000-4000-8000-000000000011',v_entry,'TEST-DR',100,0),
           ('21000000-0000-4000-8000-000000000011',v_entry,'TEST-CR',0,case when p_balanced then 100 else 90 end);
  end if;

  set constraints all immediate;
end;
$$;

select throws_ok(
  $$select public._pgtap_try_journal(true,false)$$,
  'P0001',
  'Posted journal entry is not balanced',
  'A journal posting with unequal debits and credits is rejected'
);

select throws_ok(
  $$select public._pgtap_try_journal(false,false)$$,
  'P0001',
  'Posted journal entry must contain at least two lines',
  'A posted journal entry cannot be empty'
);

drop function public._pgtap_try_journal(boolean,boolean);
select * from finish();
rollback;
