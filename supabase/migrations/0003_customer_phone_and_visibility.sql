alter table public.users
  add column if not exists phone_number text;

update public.users as u
set phone_number = coalesce(
  nullif(au.raw_user_meta_data ->> 'phone_number', ''),
  nullif(au.phone, '')
)
from auth.users as au
where au.id = u.id
  and coalesce(u.phone_number, '') = '';

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (id, email, full_name, phone_number)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    coalesce(
      nullif(new.raw_user_meta_data ->> 'phone_number', ''),
      nullif(new.phone, ''),
      ''
    )
  )
  on conflict (id) do update
    set email = excluded.email,
        full_name = case
          when public.users.full_name = '' then excluded.full_name
          else public.users.full_name
        end,
        phone_number = case
          when coalesce(public.users.phone_number, '') = '' then excluded.phone_number
          else public.users.phone_number
        end;

  return new;
end;
$$;

drop policy if exists "users_select_visible" on public.users;
create policy "users_select_visible"
on public.users
for select
to authenticated
using (
  id = auth.uid()
  or public.is_super_admin()
);

drop policy if exists "barbers_select" on public.barbers;
create policy "barbers_select"
on public.barbers
for select
to authenticated
using (true);
