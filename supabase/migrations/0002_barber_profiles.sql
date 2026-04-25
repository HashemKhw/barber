create table if not exists public.barbers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now())
);

insert into public.barbers (id, name, is_active, created_at)
select
  id,
  nullif(trim(full_name), ''),
  is_active,
  created_at
from public.users
where role = 'BARBER'
on conflict (id) do update
set
  name = excluded.name,
  is_active = excluded.is_active;

update public.barbers
set name = 'Barber'
where name is null or trim(name) = '';

alter table public.working_hours
  drop constraint if exists working_hours_barber_id_fkey;

alter table public.time_slots
  drop constraint if exists time_slots_barber_id_fkey;

alter table public.bookings
  drop constraint if exists bookings_barber_id_fkey;

alter table public.working_hours
  add constraint working_hours_barber_id_fkey
  foreign key (barber_id) references public.barbers (id) on delete cascade;

alter table public.time_slots
  add constraint time_slots_barber_id_fkey
  foreign key (barber_id) references public.barbers (id) on delete cascade;

alter table public.bookings
  add constraint bookings_barber_id_fkey
  foreign key (barber_id) references public.barbers (id) on delete cascade;

create index if not exists barbers_active_name_idx
  on public.barbers (is_active, name);

drop policy if exists "users_select_visible" on public.users;
create policy "users_select_visible"
on public.users
for select
to authenticated
using (id = auth.uid());

alter table public.barbers enable row level security;

drop policy if exists "barbers_select" on public.barbers;
create policy "barbers_select"
on public.barbers
for select
to authenticated
using (is_active = true or public.is_super_admin());

drop policy if exists "barbers_manage" on public.barbers;
create policy "barbers_manage"
on public.barbers
for all
to authenticated
using (public.is_super_admin())
with check (public.is_super_admin());

do $$
begin
  alter publication supabase_realtime add table public.barbers;
exception
  when duplicate_object then null;
end $$;
