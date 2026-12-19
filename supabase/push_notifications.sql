create table if not exists public.user_push_tokens (
  token text primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  platform text not null check (platform in ('android', 'ios')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.user_push_tokens enable row level security;

revoke all on table public.user_push_tokens from anon, authenticated;
grant select, delete on table public.user_push_tokens to service_role;

create or replace function public.register_user_push_token(
  p_token text,
  p_platform text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication is required to register a push token.';
  end if;
  if nullif(trim(p_token), '') is null then
    raise exception 'Push token cannot be empty.';
  end if;
  if p_platform not in ('android', 'ios') then
    raise exception 'Unsupported push platform: %', p_platform;
  end if;

  insert into public.user_push_tokens (token, user_id, platform)
  values (p_token, auth.uid(), p_platform)
  on conflict (token) do update
  set user_id = excluded.user_id,
      platform = excluded.platform,
      updated_at = now();
end;
$$;

create or replace function public.unregister_user_push_token(p_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication is required to unregister a push token.';
  end if;

  delete from public.user_push_tokens
  where token = p_token
    and user_id = auth.uid();
end;
$$;

revoke all on function public.register_user_push_token(text, text) from public;
revoke all on function public.unregister_user_push_token(text) from public;
grant execute on function public.register_user_push_token(text, text)
  to authenticated;
grant execute on function public.unregister_user_push_token(text)
  to authenticated;

create extension if not exists pg_cron;

create table if not exists public.class_reminder_deliveries (
  session_id uuid not null references public.class_sessions(id) on delete cascade,
  scheduled_start timestamptz not null,
  reminder_offset_minutes integer not null check (reminder_offset_minutes = 15),
  created_at timestamptz not null default now(),
  primary key (session_id, scheduled_start, reminder_offset_minutes)
);

alter table public.class_reminder_deliveries enable row level security;
revoke all on table public.class_reminder_deliveries from anon, authenticated;

create index if not exists class_sessions_reminder_lookup_idx
  on public.class_sessions (status, scheduled_start);

create or replace function public.create_due_class_reminders()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  created_count integer;
begin
  with due_sessions as (
    insert into public.class_reminder_deliveries (
      session_id,
      scheduled_start,
      reminder_offset_minutes
    )
    select id, scheduled_start, 15
    from public.class_sessions
    where status = 'scheduled'
      and scheduled_start >= now() + interval '14 minutes'
      and scheduled_start < now() + interval '16 minutes'
    on conflict do nothing
    returning session_id
  ),
  reminder_notifications as (
    select
      sessions.student_id as user_id,
      sessions.subject
    from due_sessions
    join public.class_sessions as sessions
      on sessions.id = due_sessions.session_id
    union all
    select
      sessions.teacher_id as user_id,
      sessions.subject
    from due_sessions
    join public.class_sessions as sessions
      on sessions.id = due_sessions.session_id
  ),
  inserted_notifications as (
    insert into public.notifications (user_id, category, title, body)
    select
      user_id,
      'class_reminder',
      'Class starts in 15 minutes',
      'Your ' || subject || ' class starts in 15 minutes.'
    from reminder_notifications
    returning id
  )
  select count(*) into created_count from inserted_notifications;

  return created_count;
end;
$$;

revoke all on function public.create_due_class_reminders() from public;
revoke all on function public.create_due_class_reminders()
  from anon, authenticated;

select cron.unschedule(jobid)
from cron.job
where jobname = 'lumio-class-reminders';

select cron.schedule(
  'lumio-class-reminders',
  '* * * * *',
  'select public.create_due_class_reminders();'
);
