create extension if not exists "pgcrypto";

create type public.app_role as enum ('USER', 'BARBER', 'SUPER_ADMIN');
create type public.booking_status as enum ('PENDING', 'CONFIRMED', 'CANCELLED');

create table if not exists public.users (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null unique,
  full_name text not null default '',
  avatar_url text,
  role public.app_role not null default 'USER',
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.working_hours (
  id uuid primary key default gen_random_uuid(),
  barber_id uuid not null references public.users (id) on delete cascade,
  day_of_week int not null check (day_of_week between 0 and 6),
  start_time time not null,
  end_time time not null,
  slot_duration_minutes int not null default 30 check (slot_duration_minutes in (15, 20, 30, 45, 60)),
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  unique (barber_id, day_of_week)
);

create table if not exists public.time_slots (
  id uuid primary key default gen_random_uuid(),
  barber_id uuid not null references public.users (id) on delete cascade,
  slot_date date not null,
  start_at timestamptz not null,
  end_at timestamptz not null,
  is_available boolean not null default true,
  is_enabled boolean not null default true,
  created_by uuid references public.users (id) on delete set null,
  created_at timestamptz not null default timezone('utc', now()),
  check (end_at > start_at),
  unique (barber_id, start_at, end_at)
);

create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users (id) on delete cascade,
  slot_id uuid not null references public.time_slots (id) on delete restrict,
  barber_id uuid not null references public.users (id) on delete cascade,
  booking_date date not null,
  status public.booking_status not null default 'CONFIRMED',
  created_at timestamptz not null default timezone('utc', now())
);

create unique index if not exists bookings_one_active_booking_per_slot_idx
  on public.bookings (slot_id)
  where status in ('PENDING', 'CONFIRMED');

create unique index if not exists bookings_one_active_booking_per_day_idx
  on public.bookings (user_id, booking_date)
  where status in ('PENDING', 'CONFIRMED');

create index if not exists users_role_idx on public.users (role, is_active);
create index if not exists time_slots_barber_date_idx on public.time_slots (barber_id, slot_date, start_at);
create index if not exists bookings_user_idx on public.bookings (user_id, created_at desc);
create index if not exists bookings_barber_idx on public.bookings (barber_id, created_at desc);
create index if not exists working_hours_barber_idx on public.working_hours (barber_id, day_of_week);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (id, email, full_name)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'full_name', '')
  )
  on conflict (id) do update
    set email = excluded.email,
        full_name = case
          when public.users.full_name = '' then excluded.full_name
          else public.users.full_name
        end;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

create or replace function public.is_super_admin()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1
    from public.users
    where id = auth.uid()
      and role = 'SUPER_ADMIN'
      and is_active = true
  );
$$;

create or replace function public.is_barber()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1
    from public.users
    where id = auth.uid()
      and role in ('BARBER', 'SUPER_ADMIN')
      and is_active = true
  );
$$;

create or replace function public.generate_time_slots(
  p_barber_id uuid,
  p_start_date date,
  p_end_date date
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_date date;
  v_hours record;
  v_start timestamptz;
  v_end timestamptz;
  v_count integer := 0;
begin
  if not public.is_super_admin() then
    raise exception 'not allowed';
  end if;

  v_date := p_start_date;

  while v_date <= p_end_date loop
    for v_hours in
      select *
      from public.working_hours
      where barber_id = p_barber_id
        and day_of_week = extract(dow from v_date)::int
        and is_active = true
    loop
      v_start := (v_date::text || ' ' || v_hours.start_time::text)::timestamptz;
      v_end := (v_date::text || ' ' || v_hours.end_time::text)::timestamptz;

      while v_start + make_interval(mins => v_hours.slot_duration_minutes) <= v_end loop
        insert into public.time_slots (
          barber_id,
          slot_date,
          start_at,
          end_at,
          is_available,
          is_enabled,
          created_by
        )
        values (
          p_barber_id,
          v_date,
          v_start,
          v_start + make_interval(mins => v_hours.slot_duration_minutes),
          true,
          true,
          auth.uid()
        )
        on conflict (barber_id, start_at, end_at) do nothing;

        if found then
          v_count := v_count + 1;
        end if;

        v_start := v_start + make_interval(mins => v_hours.slot_duration_minutes);
      end loop;
    end loop;

    v_date := v_date + 1;
  end loop;

  return v_count;
end;
$$;

create or replace function public.book_slot(p_slot_id uuid)
returns public.bookings
language plpgsql
security definer
set search_path = public
as $$
declare
  v_slot public.time_slots;
  v_booking public.bookings;
  v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'unauthenticated';
  end if;

  select *
  into v_slot
  from public.time_slots
  where id = p_slot_id
  for update;

  if not found then
    raise exception 'slot not found';
  end if;

  if not v_slot.is_enabled or not v_slot.is_available then
    raise exception 'slot unavailable';
  end if;

  if exists (
    select 1
    from public.bookings
    where user_id = v_user
      and booking_date = v_slot.slot_date
      and status in ('PENDING', 'CONFIRMED')
  ) then
    raise exception 'one active booking per day is allowed';
  end if;

  insert into public.bookings (user_id, slot_id, barber_id, booking_date, status)
  values (v_user, v_slot.id, v_slot.barber_id, v_slot.slot_date, 'CONFIRMED')
  returning * into v_booking;

  update public.time_slots
  set is_available = false
  where id = v_slot.id;

  return v_booking;
exception
  when unique_violation then
    raise exception 'slot already booked';
end;
$$;

create or replace function public.cancel_booking(p_booking_id uuid)
returns public.bookings
language plpgsql
security definer
set search_path = public
as $$
declare
  v_booking public.bookings;
begin
  select *
  into v_booking
  from public.bookings
  where id = p_booking_id
  for update;

  if not found then
    raise exception 'booking not found';
  end if;

  if v_booking.user_id <> auth.uid()
     and not public.is_super_admin() then
    raise exception 'not allowed';
  end if;

  update public.bookings
  set status = 'CANCELLED'
  where id = p_booking_id
  returning * into v_booking;

  update public.time_slots
  set is_available = true
  where id = v_booking.slot_id
    and is_enabled = true;

  return v_booking;
end;
$$;

alter table public.users enable row level security;
alter table public.working_hours enable row level security;
alter table public.time_slots enable row level security;
alter table public.bookings enable row level security;

create policy "users_select_visible"
on public.users
for select
to authenticated
using (
  id = auth.uid()
  or role = 'BARBER'
);

create policy "users_update_self_or_super_admin"
on public.users
for update
to authenticated
using (id = auth.uid())
with check (id = auth.uid());

create policy "working_hours_select"
on public.working_hours
for select
to authenticated
using (true);

create policy "working_hours_manage_own"
on public.working_hours
for all
to authenticated
using (public.is_super_admin())
with check (public.is_super_admin());

create policy "time_slots_select"
on public.time_slots
for select
to authenticated
using (true);

create policy "time_slots_manage_own"
on public.time_slots
for all
to authenticated
using (public.is_super_admin())
with check (public.is_super_admin());

create policy "bookings_select_scope"
on public.bookings
for select
to authenticated
using (
  user_id = auth.uid()
  or public.is_super_admin()
);

alter publication supabase_realtime add table public.users;
alter publication supabase_realtime add table public.working_hours;
alter publication supabase_realtime add table public.time_slots;
alter publication supabase_realtime add table public.bookings;
