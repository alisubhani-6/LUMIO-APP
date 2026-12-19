# lumio

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Chat attachments

Chat photos, videos, documents, and voice messages are uploaded to the private
Supabase Storage bucket `chat-attachments`. Before using chat attachments, run
[`supabase/chat_attachments.sql`](supabase/chat_attachments.sql) in the
Supabase SQL Editor to create the bucket and its participant access policies.
Text-only messaging does not require this setup.

## Admin student assignment

Before using **Pick Students**, run
[`supabase/admin_student_assignment.sql`](supabase/admin_student_assignment.sql)
in the Supabase SQL Editor. Admins can then accept unassigned students or
release students from their own roster. Releasing a student does not remove
their teacher allocations or class history.

## Push notifications

The app keeps its real-time in-app notification center. Mobile push delivery
for Android and iOS is opt-in at build time and uses Firebase Cloud Messaging
with Supabase Edge Functions. iOS 15.0 or later is required by the Firebase
SDK version used for push.

1. Create a Firebase project and register the Android app (`com.lumio.lumio`)
   and the iOS app using the Runner target's bundle identifier.
2. Add `google-services.json` under `android/app/`. Add
   `GoogleService-Info.plist` to the iOS Runner target in Xcode, enable the
   Push Notifications capability, configure an APNs authentication key in
   Firebase, and enable the Firebase Cloud Messaging API.
3. Run [`supabase/push_notifications.sql`](supabase/push_notifications.sql)
   in the Supabase SQL Editor. It creates the secure device-token registry and
   schedules idempotent class reminders for about 15 minutes before class.
4. Link this workspace and deploy the function:
   `supabase link --project-ref <project-ref>` then
   `supabase functions deploy send-push`. In Supabase Edge Function secrets,
   set `FIREBASE_SERVICE_ACCOUNT` to the Firebase service
   account JSON and `PUSH_WEBHOOK_SECRET` to a new random secret. The service
   account must be allowed to send Firebase Cloud Messaging messages. Keep
   both values private; do not commit them.
5. In Supabase Database Webhooks, create an `INSERT` webhook for
   `public.notifications` targeting
   `https://<project-ref>.supabase.co/functions/v1/send-push`. Add the header
   `x-push-webhook-secret` with the same value as the Edge Function secret and
   configure the webhook to send the row as `record`.
6. Build/run the app with
   `--dart-define=LUMIO_ENABLE_PUSH_NOTIFICATIONS=true` after adding the
   Firebase platform configuration. The app requests notification permission
   on sign-in, registers the device token with Supabase, shows foreground
   notifications, and opens the user's dashboard when a push is tapped.

Until Firebase and Supabase are configured, push stays disabled and the
existing in-app notification center continues to work. Web push is not
configured.
