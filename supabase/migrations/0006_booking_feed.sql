create or replace function public.fetch_booking_feed(p_barber_id uuid default null)
returns table(
  id uuid,
  user_id uuid,
  slot_id uuid,
  barber_id uuid,
  status text,
  created_at timestamptz,
  customer jsonb,
  barber jsonb,
  slot jsonb
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_scope_barber uuid;
begin
  if public.is_super_admin() then
    v_scope_barber := p_barber_id;
  else
    v_scope_barber := public.current_barber_id();
    if v_scope_barber is null then
      raise exception 'not allowed';
    end if;
    if p_barber_id is not null and p_barber_id <> v_scope_barber then
      raise exception 'not allowed';
    end if;
  end if;

  return query
  select
    b.id,
    b.user_id,
    b.slot_id,
    b.barber_id,
    b.status::text,
    b.created_at,
    jsonb_build_object(
      'id', u.id,
      'email', u.email,
      'full_name', u.full_name,
      'phone_number', u.phone_number,
      'avatar_url', u.avatar_url,
      'role', u.role,
      'is_active', u.is_active,
      'created_at', u.created_at
    ) as customer,
    jsonb_build_object(
      'id', br.id,
      'name', br.name,
      'user_id', br.user_id,
      'phone_number', br.phone_number,
      'avatar_url', br.avatar_url,
      'is_active', br.is_active,
      'created_at', br.created_at
    ) as barber,
    jsonb_build_object(
      'id', ts.id,
      'barber_id', ts.barber_id,
      'slot_date', ts.slot_date,
      'start_at', ts.start_at,
      'end_at', ts.end_at,
      'is_available', ts.is_available,
      'is_enabled', ts.is_enabled,
      'created_by', ts.created_by
    ) as slot
  from public.bookings b
  join public.users u on u.id = b.user_id
  join public.barbers br on br.id = b.barber_id
  join public.time_slots ts on ts.id = b.slot_id
  where v_scope_barber is null or b.barber_id = v_scope_barber
  order by b.created_at desc;
end;
$$;
