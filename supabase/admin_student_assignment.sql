create or replace function public.is_lumio_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role = 'admin'
  );
$$;

revoke all on function public.is_lumio_admin() from public;
grant execute on function public.is_lumio_admin() to authenticated;

drop policy if exists "Admins can read unassigned and owned students"
  on public.student_profiles;
create policy "Admins can read unassigned and owned students"
  on public.student_profiles
  for select
  to authenticated
  using (
    public.is_lumio_admin()
    and (primary_admin_id is null or primary_admin_id = auth.uid())
  );

drop policy if exists "Admins can claim and release students"
  on public.student_profiles;
create policy "Admins can claim and release students"
  on public.student_profiles
  for update
  to authenticated
  using (
    public.is_lumio_admin()
    and (primary_admin_id is null or primary_admin_id = auth.uid())
  )
  with check (
    public.is_lumio_admin()
    and (primary_admin_id is null or primary_admin_id = auth.uid())
  );

drop policy if exists "Admins can read unassigned and owned student profiles"
  on public.profiles;
create policy "Admins can read unassigned and owned student profiles"
  on public.profiles
  for select
  to authenticated
  using (
    public.is_lumio_admin()
    and role = 'student'
    and exists (
      select 1
      from public.student_profiles
      where student_profiles.user_id = profiles.id
        and (
          student_profiles.primary_admin_id is null
          or student_profiles.primary_admin_id = auth.uid()
        )
    )
  );
