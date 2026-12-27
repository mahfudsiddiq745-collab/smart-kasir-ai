alter table public.products add column barcode text not null default '';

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
                                 min_stock, tracks_stock, version, last_op_id, barcode)
    values ((payload->>'id')::uuid, payload->>'name', payload->>'category',
            (payload->>'price')::bigint, (payload->>'cost')::bigint,
            (payload->>'stock')::int, (payload->>'min_stock')::int,
            (payload->>'tracks_stock')::boolean, base + 1,
            (payload->>'op_id')::uuid, coalesce(payload->>'barcode', ''));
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
    version = base + 1,
    last_op_id = (payload->>'op_id')::uuid
  where id = current_row.id;
  return 'accepted';
end $$;
