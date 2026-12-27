alter table public.products add column deleted boolean not null default false;

create table public.categories (
  name text primary key check (char_length(name) between 1 and 40),
  deleted boolean not null default false
);

create table public.stock_movements (
  id uuid primary key,
  product_id uuid not null references public.products (id),
  delta integer not null check (delta <> 0),
  created_at timestamptz not null default now(),
  created_by uuid not null default auth.uid()
);

alter table public.categories enable row level security;
alter table public.stock_movements enable row level security;
create policy "staf membaca kategori" on public.categories
  for select to authenticated using (public.my_role() is not null);
create policy "pemilik membaca mutasi stok" on public.stock_movements
  for select to authenticated using (public.my_role() = 'pemilik');
grant select on public.categories, public.stock_movements to authenticated;

create or replace function public.upsert_product(payload jsonb) returns text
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
                                 min_stock, tracks_stock, version, last_op_id, barcode, deleted)
    values ((payload->>'id')::uuid, payload->>'name', payload->>'category',
            (payload->>'price')::bigint, (payload->>'cost')::bigint,
            (payload->>'stock')::int, (payload->>'min_stock')::int,
            (payload->>'tracks_stock')::boolean, base + 1,
            (payload->>'op_id')::uuid, coalesce(payload->>'barcode', ''),
            coalesce((payload->>'deleted')::boolean, false));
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
    -- Aplikasi versi lama tidak mengirim barcode: jangan dihapus.
    barcode = coalesce(payload->>'barcode', current_row.barcode),
    deleted = coalesce((payload->>'deleted')::boolean, current_row.deleted),
    version = base + 1,
    last_op_id = (payload->>'op_id')::uuid
  where id = current_row.id;
  return 'accepted';
end $$;

create function public.adjust_stock(payload jsonb) returns text
language plpgsql security definer set search_path = '' as $$
declare
  inserted integer;
begin
  if public.my_role() is distinct from 'pemilik' then
    raise exception 'Hanya pemilik yang boleh mengubah stok' using errcode = '42501';
  end if;
  insert into public.stock_movements (id, product_id, delta)
  values ((payload->>'op_id')::uuid, (payload->>'product_id')::uuid,
          (payload->>'delta')::int)
  on conflict (id) do nothing;
  get diagnostics inserted = row_count;
  if inserted = 0 then return 'duplicate'; end if;
  update public.products set stock = stock + (payload->>'delta')::int
   where id = (payload->>'product_id')::uuid;
  return 'accepted';
end $$;

create function public.set_category(payload jsonb) returns text
language plpgsql security definer set search_path = '' as $$
begin
  if public.my_role() is distinct from 'pemilik' then
    raise exception 'Hanya pemilik yang boleh mengubah kategori' using errcode = '42501';
  end if;
  insert into public.categories (name, deleted)
  values (payload->>'name', (payload->>'deleted')::boolean)
  on conflict (name) do update set deleted = excluded.deleted;
  return 'accepted';
end $$;

revoke execute on function public.adjust_stock(jsonb) from public, anon;
revoke execute on function public.set_category(jsonb) from public, anon;
grant execute on function public.adjust_stock(jsonb) to authenticated;
grant execute on function public.set_category(jsonb) to authenticated;
