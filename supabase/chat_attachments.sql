insert into storage.buckets (id, name, public)
values ('chat-attachments', 'chat-attachments', false)
on conflict (id) do update set public = false;

drop policy if exists "Chat participants can upload attachments"
  on storage.objects;
create policy "Chat participants can upload attachments"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'chat-attachments'
    and auth.uid()::text in (
      split_part((storage.foldername(name))[1], '_', 1),
      split_part((storage.foldername(name))[1], '_', 2)
    )
  );

drop policy if exists "Chat participants can read attachments"
  on storage.objects;
create policy "Chat participants can read attachments"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'chat-attachments'
    and exists (
      select 1
      from public.chat_messages
      where chat_messages.conversation_key = (storage.foldername(name))[1]
        and auth.uid()::text in (
          chat_messages.sender_id::text,
          chat_messages.receiver_id::text
        )
    )
  );
