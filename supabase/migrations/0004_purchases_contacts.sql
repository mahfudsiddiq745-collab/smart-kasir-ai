create table public.contacts (
  id uuid primary key,
  kind text not null check (kind in ('pelanggan', 'supplier')),
  name text not null,
  phone text not null default '',
  address text not null default '',
  deleted boolean not null default false
);

create table public.purchases (
  id uuid primary key,
  bought_at timestamptz not null,
  total bigint not null check (total >= 0),
  payload jsonb not null,
  created_by uuid not null default auth.uid()
);

alter table public.contacts enable row level security;
alter table public.purchases enable row level security;
create policy "staf membaca kontak" on public.contacts
  for select to authenticated using (
    public.my_role() = 'pemilik'
    or (public.my_role() = 'kasir' and kind = 'pelanggan'));
create policy "pemilik membaca pembelian" on public.purchases
  for select to authenticated using (public.my_role() = 'pemilik');
grant select on public.contacts, public.purchases to authenticated;

create function public.set_contact(payload jsonb) returns text
language plpgsql security definer set search_path = '' as $$
begin
  if public.my_role() is null then
    raise exception 'Akun tidak memiliki akses' using errcode = '42501';
  end if;
  if public.my_role() <> 'pemilik' and (payload->>'kind' <> 'pelanggan'
      or (payload->>'deleted')::boolean) then
    raise exception 'Hanya pemilik yang boleh melakukan ini' using errcode = '42501';
  end if;
  insert into public.contacts as c (id, kind, name, phone, address, deleted)
  values ((payload->>'id')::uuid, payload->>'kind', payload->>'name',
          payload->>'phone', payload->>'address', (payload->>'deleted')::boolean)
  on conflict (id) do update set
    name = excluded.name, phone = excluded.phone,
    address = excluded.address, deleted = excluded.deleted
  where c.kind = excluded.kind;
  return 'accepted';
end $$;

create function public.record_purchase(payload jsonb) returns text
language plpgsql security definer set search_path = '' as $$
declare
  purchase_id uuid := (payload->>'id')::uuid;
  item jsonb;
  computed bigint := 0;
  existing jsonb;
  affected integer;
begin
  if public.my_role() is distinct from 'pemilik' then
    raise exception 'Hanya pemilik yang boleh mencatat pembelian' using errcode = '42501';
  end if;
  for item in select * from jsonb_array_elements(payload->'items') loop
    if (item->>'qty')::int <= 0 or (item->>'cost')::bigint < 0 then
      raise exception 'Jumlah atau harga tidak valid';
    end if;
    computed := computed + (item->>'qty')::int * (item->>'cost')::bigint;
  end loop;
  if jsonb_array_length(payload->'items') = 0
     or computed <> (payload->>'total')::bigint then
    raise exception 'Total pembelian tidak cocok';
  end if;

  insert into public.purchases (id, bought_at, total, payload)
  values (purchase_id, (payload->>'created_at')::timestamptz, computed, payload)
  on conflict (id) do nothing;
  get diagnostics affected = row_count;
  if affected = 0 then
    select p.payload into existing from public.purchases p where p.id = purchase_id;
    if existing = payload then return 'duplicate'; end if;
    return 'conflict';
  end if;

  for item in select * from jsonb_array_elements(payload->'items') loop
    update public.products
       set stock = stock + (item->>'qty')::int, cost = (item->>'cost')::bigint
     where id = (item->>'product_id')::uuid;
    get diagnostics affected = row_count;
    if affected = 0 then raise exception 'Barang tidak ditemukan di server'; end if;
  end loop;
  return 'accepted';
end $$;

revoke execute on function public.set_contact(jsonb) from public, anon;
revoke execute on function public.record_purchase(jsonb) from public, anon;
grant execute on function public.set_contact(jsonb) to authenticated;
grant execute on function public.record_purchase(jsonb) to authenticated;
