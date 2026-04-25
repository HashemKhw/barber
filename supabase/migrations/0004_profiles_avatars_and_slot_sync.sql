alter table public.barbers
  add column if not exists phone_number text,
  add column if not exists avatar_url text;

update public.users
set full_name = split_part(email, '@', 1)
where coalesce(trim(full_name), '') = ''
  and coalesce(trim(email), '') <> '';

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do nothing;

drop policy if exists "avatars_select" on storage.objects;
create policy "avatars_select"
on storage.objects
for select
to authenticated
using (bucket_id = 'avatars');

drop policy if exists "avatars_insert" on storage.objects;
create policy "avatars_insert"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'avatars'
  and (
    (split_part(name, '/', 1) = 'users' and split_part(name, '/', 2) = auth.uid()::text)
    or public.is_super_admin()
  )
);

drop policy if exists "avatars_update" on storage.objects;
create policy "avatars_update"
on storage.objects
for update
to authenticated
using (
  bucket_id = 'avatars'
  and (
    (split_part(name, '/', 1) = 'users' and split_part(name, '/', 2) = auth.uid()::text)
    or public.is_super_admin()
  )
)
with check (
  bucket_id = 'avatars'
  and (
    (split_part(name, '/', 1) = 'users' and split_part(name, '/', 2) = auth.uid()::text)
    or public.is_super_admin()
  )
);

drop policy if exists "avatars_delete" on storage.objects;
create policy "avatars_delete"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'avatars'
  and (
    (split_part(name, '/', 1) = 'users' and split_part(name, '/', 2) = auth.uid()::text)
    or public.is_super_admin()
  )
);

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
  if not public.is_super_admin() then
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
