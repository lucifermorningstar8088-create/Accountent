-- Enforce balanced, non-empty posted journal entries at transaction commit.
-- Deferred validation permits the header and lines to be inserted in one transaction.

create or replace function public.assert_journal_entry_balanced()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_entry_id uuid;
  v_status text;
  v_line_count bigint;
  v_debits numeric;
  v_credits numeric;
begin
  if tg_table_name = 'journal_entries' then
    v_entry_id := coalesce(new.id, old.id);
  else
    v_entry_id := coalesce(new.journal_entry_id, old.journal_entry_id);
  end if;

  select status into v_status
  from public.journal_entries
  where id = v_entry_id;

  -- A deleted/reversed entry is not required to remain as a live posting.
  if not found or v_status <> 'POSTED' then
    return null;
  end if;

  select count(*), coalesce(sum(debit_paise),0), coalesce(sum(credit_paise),0)
    into v_line_count, v_debits, v_credits
  from public.journal_lines
  where journal_entry_id = v_entry_id;

  if v_line_count < 2 then
    raise exception 'Posted journal entry must contain at least two lines'
      using errcode = 'P0001';
  end if;

  if v_debits <> v_credits then
    raise exception 'Posted journal entry is not balanced'
      using errcode = 'P0001';
  end if;

  return null;
end;
$$;

revoke all on function public.assert_journal_entry_balanced() from public;

create constraint trigger journal_entry_balance_header
after insert or update on public.journal_entries
deferrable initially deferred
for each row execute function public.assert_journal_entry_balanced();

create constraint trigger journal_entry_balance_lines
after insert or update or delete on public.journal_lines
deferrable initially deferred
for each row execute function public.assert_journal_entry_balanced();

-- Journal mutations must happen through trusted posting RPCs, not client table writes.
revoke insert, update, delete on public.journal_entries from authenticated;
revoke insert, update, delete on public.journal_lines from authenticated;
grant select on public.journal_entries, public.journal_lines to authenticated;
