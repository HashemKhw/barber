alter table public.barbers
  add column if not exists user_id uuid unique references public.users (id) on delete set null;

update public.barbers b
set user_id = u.id
from public.users u
where u.role = 'BARBER'
  and b.user_id is null
  and (
    lower(coalesce(b.name, '')) = lower(coalesce(u.full_name, ''))
    or b.id = u.id
  );

create or replace function public.current_barber_id()
returns uuid
language sql
security definer
stable
set search_path = public
as $$
  select id
  from public.barbers
  where user_id = auth.uid()
    and is_active = true
  limit 1;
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
  if not public.is_super_admin()
     and public.current_barber_id() is distinct from p_barber_id then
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

create or replace function public.sync_time_slots(
  p_barber_id uuid,
  p_start_date date,
  p_end_date date
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_date date;
  v_hours record;
  v_start timestamptz;
  v_end timestamptz;
  v_added integer := 0;
  v_removed integer := 0;
begin
  if not public.is_super_admin()
     and public.current_barber_id() is distinct from p_barber_id then
    raise exception 'not allowed';
  end if;

  delete from public.time_slots ts
  where ts.barber_id = p_barber_id
    and ts.slot_date between p_start_date and p_end_date
    and not exists (
      select 1
      from public.bookings b
      where b.slot_id = ts.id
        and b.status in ('PENDING', 'CONFIRMED')
    );

  get diagnostics v_removed = row_count;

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
          v_added := v_added + 1;
        end if;

        v_start := v_start + make_interval(mins => v_hours.slot_duration_minutes);
      end loop;
    end loop;

    v_date := v_date + 1;
  end loop;

  return jsonb_build_object(
    'added', v_added,
    'removed', v_removed
  );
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
     and not public.is_super_admin()
     and v_booking.barber_id <> public.current_barber_id() then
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

drop policy if exists "users_select_visible" on public.users;
create policy "users_select_visible"
on public.users
for select
to authenticated
using (
  id = auth.uid()
  or public.is_super_admin()
  or public.current_barber_id() is not null
);

drop policy if exists "working_hours_manage_own" on public.working_hours;
create policy "working_hours_manage_own"
on public.working_hours
for all
to authenticated
using (
  public.is_super_admin()
  or barber_id = public.current_barber_id()
)
with check (
  public.is_super_admin()
  or barber_id = public.current_barber_id()
);

drop policy if exists "time_slots_manage_own" on public.time_slots;
create policy "time_slots_manage_own"
on public.time_slots
for all
to authenticated
using (
  public.is_super_admin()
  or barber_id = public.current_barber_id()
)
with check (
  public.is_super_admin()
  or barber_id = public.current_barber_id()
);

drop policy if exists "bookings_select_scope" on public.bookings;
create policy "bookings_select_scope"
on public.bookings
for select
to authenticated
using (
  user_id = auth.uid()
  or public.is_super_admin()
  or barber_id = public.current_barber_id()
);
