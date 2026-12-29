create table public.store_settings (
  id integer primary key default 1 check (id = 1),
  name text not null check (char_length(name) between 1 and 40)
);

alter table public.store_settings enable row level security;
create policy "staf membaca pengaturan toko" on public.store_settings
  for select to authenticated using (public.my_role() is not null);
grant select on public.store_settings to authenticated;

create function public.set_store_name(payload jsonb) returns text
language plpgsql security definer set search_path = '' as $$
begin
  if public.my_role() is distinct from 'pemilik' then
    raise exception 'Hanya pemilik yang boleh mengubah nama toko' using errcode = '42501';
  end if;
  insert into public.store_settings (id, name) values (1, payload->>'name')
  on conflict (id) do update set name = excluded.name;
  return 'accepted';
end $$;

revoke execute on function public.set_store_name(jsonb) from public, anon;
grant execute on function public.set_store_name(jsonb) to authenticated;
