create table public.expenses (
  id uuid primary key,
  spent_at timestamptz not null,
  category text not null,
  note text not null default '',
  amount bigint not null check (amount > 0),
  deleted boolean not null default false
);

alter table public.expenses enable row level security;
create policy "pemilik membaca pengeluaran" on public.expenses
  for select to authenticated using (public.my_role() = 'pemilik');
grant select on public.expenses to authenticated;
grant select, insert, update on public.profiles to service_role;

create function public.set_expense(payload jsonb) returns text
language plpgsql security definer set search_path = '' as $$
begin
  if public.my_role() is distinct from 'pemilik' then
    raise exception 'Hanya pemilik yang boleh mencatat pengeluaran' using errcode = '42501';
  end if;
  insert into public.expenses (id, spent_at, category, note, amount, deleted)
  values ((payload->>'id')::uuid, (payload->>'spent_at')::timestamptz,
          payload->>'category', payload->>'note', (payload->>'amount')::bigint,
          (payload->>'deleted')::boolean)
  on conflict (id) do update set
    spent_at = excluded.spent_at, category = excluded.category,
    note = excluded.note, amount = excluded.amount, deleted = excluded.deleted;
  return 'accepted';
end $$;

revoke execute on function public.set_expense(jsonb) from public, anon;
grant execute on function public.set_expense(jsonb) to authenticated;
