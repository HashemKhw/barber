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
drop policy if exists "barbers_manage" on public.barbers;
drop policy if exists "barbers_select_visible" on public.barbers;
drop policy if exists "barbers_insert_super_admin" on public.barbers;
drop policy if exists "barbers_update_scope" on public.barbers;
drop policy if exists "barbers_delete_super_admin" on public.barbers;

create policy "barbers_select_visible"
on public.barbers
for select
to authenticated
using (
  is_active = true
  or public.is_super_admin()
  or user_id = auth.uid()
);

create policy "barbers_insert_super_admin"
on public.barbers
for insert
to authenticated
with check (public.is_super_admin());

create policy "barbers_update_scope"
on public.barbers
for update
to authenticated
using (
  public.is_super_admin()
  or user_id = auth.uid()
)
with check (
  public.is_super_admin()
  or user_id = auth.uid()
);

create policy "barbers_delete_super_admin"
on public.barbers
for delete
to authenticated
using (public.is_super_admin());

drop policy if exists "avatars_insert" on storage.objects;
create policy "avatars_insert"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'avatars'
  and (
    (split_part(name, '/', 1) = 'users' and split_part(name, '/', 2) = auth.uid()::text)
    or (split_part(name, '/', 1) = 'barbers' and split_part(name, '/', 2) = public.current_barber_id()::text)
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
    or (split_part(name, '/', 1) = 'barbers' and split_part(name, '/', 2) = public.current_barber_id()::text)
    or public.is_super_admin()
  )
)
with check (
  bucket_id = 'avatars'
  and (
    (split_part(name, '/', 1) = 'users' and split_part(name, '/', 2) = auth.uid()::text)
    or (split_part(name, '/', 1) = 'barbers' and split_part(name, '/', 2) = public.current_barber_id()::text)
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
    or (split_part(name, '/', 1) = 'barbers' and split_part(name, '/', 2) = public.current_barber_id()::text)
    or public.is_super_admin()
  )
);
