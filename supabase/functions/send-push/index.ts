import { createClient } from "npm:@supabase/supabase-js@2";

type FirebaseServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

type NotificationRecord = {
  id: string;
  user_id: string;
  category: string;
  title: string;
  body: string;
};

const supabaseUrl = Deno.env.get("SUPABASE_URL");
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const webhookSecret = Deno.env.get("PUSH_WEBHOOK_SECRET");
const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
const supabase =
  supabaseUrl && serviceRoleKey
    ? createClient(supabaseUrl, serviceRoleKey)
    : null;

let cachedAccessToken: string | null = null;
let cachedAccessTokenExpiresAt = 0;

Deno.serve(async (request) => {
  if (request.method !== "POST") {
    return Response.json({ error: "Method not allowed." }, { status: 405 });
  }
  if (!webhookSecret || request.headers.get("x-push-webhook-secret") !== webhookSecret) {
    return Response.json({ error: "Unauthorized." }, { status: 401 });
  }
  if (!supabase || !serviceAccountJson) {
    console.error("Missing Supabase or Firebase service configuration.");
    return Response.json({ error: "Push service is not configured." }, { status: 500 });
  }

  const payload = await request.json();
  const notification = payload?.record as NotificationRecord | undefined;
  if (
    !notification?.id ||
    !notification.user_id ||
    !notification.title ||
    !notification.body
  ) {
    return Response.json({ error: "Invalid notification record." }, { status: 400 });
  }

  const { data: registrations, error } = await supabase
    .from("user_push_tokens")
    .select("token")
    .eq("user_id", notification.user_id);
  if (error) {
    console.error("Unable to load push tokens:", error.message);
    return Response.json({ error: "Unable to load device tokens." }, { status: 500 });
  }
  if (!registrations?.length) return Response.json({ sent: 0 });

  const serviceAccount = parseServiceAccount(serviceAccountJson);
  const accessToken = await getAccessToken(serviceAccount);
  const results = await Promise.all(
    registrations.map(async ({ token }: { token: string }) => {
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`,
        {
          method: "POST",
          headers: {
            authorization: `Bearer ${accessToken}`,
            "content-type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token,
              notification: {
                title: notification.title,
                body: notification.body,
              },
              data: {
                notification_id: notification.id,
                category: notification.category,
              },
              android: { priority: "HIGH" },
              apns: { payload: { aps: { sound: "default" } } },
            },
          }),
        },
      );

      if (response.ok) return { sent: true };

      const responseBody = await response.text();
      if (response.status === 404 || responseBody.includes('"UNREGISTERED"')) {
        const { error: deleteError } = await supabase
          .from("user_push_tokens")
          .delete()
          .eq("token", token);
        if (deleteError) {
          console.error("Unable to remove stale push token:", deleteError.message);
        }
      }
      console.error("FCM send failed:", response.status, responseBody);
      return { sent: false };
    }),
  );

  const sent = results.filter((result) => result.sent).length;
  const failed = results.length - sent;
  return Response.json({ sent, failed }, { status: failed ? 502 : 200 });
});

function parseServiceAccount(value: string): FirebaseServiceAccount {
  const account = JSON.parse(value) as FirebaseServiceAccount;
  if (!account.project_id || !account.client_email || !account.private_key) {
    throw new Error("Firebase service account is missing required fields.");
  }
  return account;
}

async function getAccessToken(
  serviceAccount: FirebaseServiceAccount,
): Promise<string> {
  if (cachedAccessToken && Date.now() < cachedAccessTokenExpiresAt - 60_000) {
    return cachedAccessToken;
  }

  const issuedAt = Math.floor(Date.now() / 1000);
  const unsignedToken = [
    encodeBase64Url(JSON.stringify({ alg: "RS256", typ: "JWT" })),
    encodeBase64Url(
      JSON.stringify({
        iss: serviceAccount.client_email,
        scope: "https://www.googleapis.com/auth/firebase.messaging",
        aud: "https://oauth2.googleapis.com/token",
        iat: issuedAt,
        exp: issuedAt + 3600,
      }),
    ),
  ].join(".");
  const privateKey = await crypto.subtle.importKey(
    "pkcs8",
    decodePrivateKey(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    privateKey,
    new TextEncoder().encode(unsignedToken),
  );
  const assertion = `${unsignedToken}.${encodeBase64Url(new Uint8Array(signature))}`;
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!response.ok) {
    console.error("Google OAuth token request failed:", response.status);
    throw new Error("Unable to authenticate with Firebase Cloud Messaging.");
  }

  const tokenResponse = await response.json();
  if (typeof tokenResponse.access_token !== "string") {
    throw new Error("Google OAuth response did not contain an access token.");
  }
  cachedAccessToken = tokenResponse.access_token;
  cachedAccessTokenExpiresAt = Date.now() + 3_500_000;
  return cachedAccessToken;
}

function decodePrivateKey(pem: string): Uint8Array {
  const encoded = pem
    .replace(/\\n/g, "\n")
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");
  const bytes = atob(encoded);
  return Uint8Array.from(bytes, (character) => character.charCodeAt(0));
}

function encodeBase64Url(value: string | Uint8Array): string {
  const bytes =
    typeof value === "string" ? new TextEncoder().encode(value) : value;
  const binary = Array.from(bytes, (byte) => String.fromCharCode(byte)).join("");
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}
