-- Jalankan seluruh isi file ini di Supabase > SQL Editor (satu kali).

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null,
  role text not null check (role in ('pemilik', 'kasir')),
  active boolean not null default true
);

create table public.products (
  id uuid primary key,
  name text not null,
  category text not null,
  price bigint not null check (price >= 0),
  cost bigint not null check (cost >= 0),
  stock integer not null default 0,  -- boleh minus: tanda perlu dicek
  min_stock integer not null default 5,
  tracks_stock boolean not null default true,
  version integer not null default 1,
  last_op_id uuid
);

create table public.sales (
  id uuid primary key,
  sold_at timestamptz not null,
  cashier_id uuid not null,
  total bigint not null check (total >= 0),
  paid bigint not null,
  payload jsonb not null,
  received_at timestamptz not null default now(),
  received_from uuid not null default auth.uid()
);

create index sales_sold_at_idx on public.sales (sold_at);

-- Hak akses. Akun tanpa baris di profiles tidak bisa melihat apa pun.
create function public.my_role() returns text
language sql stable security definer set search_path = '' as $$
  select role from public.profiles where id = auth.uid() and active
$$;

alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.sales enable row level security;

create policy "baca profil sendiri" on public.profiles
  for select to authenticated using (id = auth.uid());
create policy "staf membaca barang" on public.products
  for select to authenticated using (public.my_role() is not null);
create policy "pemilik membaca penjualan" on public.sales
  for select to authenticated using (public.my_role() = 'pemilik');
-- Tidak ada policy insert/update: penulisan hanya lewat fungsi di bawah.

create function public.record_sale(payload jsonb) returns text
language plpgsql security definer set search_path = '' as $$
declare
  sale_id uuid := (payload->>'id')::uuid;
  item jsonb;
  computed bigint := 0;
  existing jsonb;
  inserted integer;
begin
  if public.my_role() is null then
    raise exception 'Akun tidak memiliki akses' using errcode = '42501';
  end if;

  for item in select * from jsonb_array_elements(payload->'items') loop
    if (item->>'qty')::int <= 0 or (item->>'price')::bigint < 0 then
      raise exception 'Jumlah atau harga tidak valid';
    end if;
    computed := computed + (item->>'qty')::int * (item->>'price')::bigint;
  end loop;

  if computed = 0 and jsonb_array_length(payload->'items') = 0 then
    raise exception 'Penjualan kosong';
  end if;
  if computed <> (payload->>'total')::bigint
     or (payload->>'paid')::bigint < computed then
    raise exception 'Total pembayaran tidak cocok';
  end if;

  insert into public.sales (id, sold_at, cashier_id, total, paid, payload)
  values (sale_id, (payload->>'created_at')::timestamptz,
          (payload->>'cashier_id')::uuid, computed,
          (payload->>'paid')::bigint, payload)
  on conflict (id) do nothing;
  get diagnostics inserted = row_count;

  if inserted = 0 then
    select s.payload into existing from public.sales s where s.id = sale_id;
    if existing = payload then return 'duplicate'; end if;
    return 'conflict';
  end if;

  for item in select * from jsonb_array_elements(payload->'items') loop
    update public.products
       set stock = stock - (item->>'qty')::int
     where id = (item->>'product_id')::uuid and tracks_stock;
  end loop;
  return 'accepted';
end $$;

create function public.upsert_product(payload jsonb) returns text
language plpgsql security definer set search_path = '' as $$
declare
  current_row public.products%rowtype;
  base integer := (payload->>'base_version')::int;
begin
  if public.my_role() is distinct from 'pemilik' then
    raise exception 'Hanya pemilik yang boleh mengubah barang' using errcode = '42501';
  end if;

  select * into current_row from public.products
   where id = (payload->>'id')::uuid for update;

  if not found then
    insert into public.products (id, name, category, price, cost, stock,
                                 min_stock, tracks_stock, version, last_op_id)
    values ((payload->>'id')::uuid, payload->>'name', payload->>'category',
            (payload->>'price')::bigint, (payload->>'cost')::bigint,
            (payload->>'stock')::int, (payload->>'min_stock')::int,
            (payload->>'tracks_stock')::boolean, base + 1,
            (payload->>'op_id')::uuid);
    return 'accepted';
  end if;

  if current_row.last_op_id = (payload->>'op_id')::uuid then return 'duplicate'; end if;
  if current_row.version <> base then return 'conflict'; end if;

  update public.products set
    name = payload->>'name',
    category = payload->>'category',
    price = (payload->>'price')::bigint,
    cost = (payload->>'cost')::bigint,
    min_stock = (payload->>'min_stock')::int,
    tracks_stock = (payload->>'tracks_stock')::boolean,
    version = base + 1,
    last_op_id = (payload->>'op_id')::uuid
  where id = current_row.id;
  return 'accepted';
end $$;

revoke execute on function public.record_sale(jsonb) from public, anon;
revoke execute on function public.upsert_product(jsonb) from public, anon;
grant execute on function public.record_sale(jsonb) to authenticated;
grant execute on function public.upsert_product(jsonb) to authenticated;
grant select on public.profiles, public.products, public.sales to authenticated;

revoke execute on function public.my_role() from public, anon;
grant execute on function public.my_role() to authenticated;
