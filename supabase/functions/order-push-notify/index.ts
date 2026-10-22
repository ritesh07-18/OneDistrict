// Sends a Firebase Cloud Messaging push notification to ONE or MORE
// specific users' devices (customer and/or store owner).
//
// Triggered automatically by the grocery order flow in Postgres:
//   - `grocery_notify()` inserts an in-app `notifications` row for a
//     recipient AND fires this function via pg_net, so both the customer
//     and the store get a real push at every order step (placed →
//     accepted → preparing → packed → out for delivery → delivered).
//
// Auth: an optional admin bearer token is accepted for manual tests. Like the
// `auto-push-notifications` function, internal Postgres (pg_net) calls come
// without a token and are allowed.
//
// Setup:
//   1. Set FCM_SERVICE_ACCOUNT env var (full Firebase service-account JSON on
//      one line) in Supabase Dashboard > Edge Functions > order-push-notify.
//   2. Deploy: supabase functions deploy order-push-notify --no-verify-jwt
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { serve } from "https://deno.land/std@0.177.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function base64Url(data: Uint8Array): string {
  let binary = "";
  for (const b of data) binary += String.fromCharCode(b);
  return btoa(binary)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
}

function enc(obj: object): string {
  return base64Url(new TextEncoder().encode(JSON.stringify(obj)));
}

async function signRsa256(pem: string, data: string): Promise<Uint8Array> {
  const pemBody = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s+/g, "");
  const binary = Uint8Array.from(atob(pemBody), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    binary.buffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  return new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      key,
      new TextEncoder().encode(data),
    ),
  );
}

async function getFcmAccessToken(sa: Record<string, unknown>): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const unsigned = `${enc({ alg: "RS256", typ: "JWT" })}.${enc({
    iss: sa["client_email"],
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: sa["token_uri"],
    iat: now,
    exp: now + 3600,
  })}`;
  const sig = await signRsa256(String(sa["private_key"]), unsigned);
  const jwt = `${unsigned}.${base64Url(sig)}`;
  const res = await fetch(String(sa["token_uri"]), {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=${jwt}`,
  });
  const json = await res.json();
  if (!json.access_token) {
    throw new Error("Failed to get FCM access token: " + JSON.stringify(json));
  }
  return json.access_token;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const json = (data: unknown, status = 200) =>
    new Response(JSON.stringify(data), {
      status,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });

  try {
    // Optional admin verification for manual calls. Internal pg_net triggers
    // (no token) are allowed, matching the auto-push-notifications pattern.
    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.startsWith("Bearer ")
      ? authHeader.slice("Bearer ".length).trim()
      : "";

    if (token) {
      const authClient = createClient(
        Deno.env.get("SUPABASE_URL")!,
        Deno.env.get("SUPABASE_ANON_KEY")!,
      );
      const { data: { user }, error: authError } =
        await authClient.auth.getUser(token);
      if (authError || !user) {
        return json({ error: "Unauthorized: invalid token" }, 401);
      }
      const userMeta = user.user_metadata ?? {};
      const appMeta = user.app_metadata ?? {};
      const isAdmin =
        appMeta.is_admin === true ||
        userMeta.is_admin === true ||
        user.email === "7398500509@onedistrict.app";
      if (!isAdmin) {
        return json({ error: "Forbidden: admin only" }, 403);
      }
    }

    const { user_id, user_ids, title, body, data, data_only } = await req.json();
    if (!title) return json({ error: "title is required" }, 400);

    const recipients: string[] = [];
    if (Array.isArray(user_ids)) {
      for (const id of user_ids) {
        if (typeof id === "string" && id.length === 36) recipients.push(id);
      }
    }
    if (typeof user_id === "string" && user_id.length === 36) {
      recipients.push(user_id);
    }
    if (recipients.length === 0) {
      return json({ error: "user_id or user_ids required", sent: 0 });
    }

    const saJson = Deno.env.get("FCM_SERVICE_ACCOUNT");
    if (!saJson) {
      return json({ error: "FCM_SERVICE_ACCOUNT env var not set" }, 500);
    }
    const sa = JSON.parse(saJson);

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const { data: rows, error: dbError } = await supabase
      .from("device_tokens")
      .select("token")
      .in("user_id", recipients);
    if (dbError) throw dbError;

    // FCM data values must be strings.
    const dataMap: Record<string, string> =
      typeof data === "object" && data !== null
        ? Object.fromEntries(
            Object.entries(data).map(([k, v]) => [k, String(v)]),
          )
        : {};

    // Data-only messages are never rendered by the OS: they always reach the
    // app's foreground/background handlers, which filter them and ring the
    // loud whistle. Partner notifications are sent this way (see migration
    // 073) so a customer/store push can never leak into the partner app and
    // the app fully controls the alert. A `notification` block is kept for
    // everyone else (customer/store) so their tray notifications still work.
    const buildMessage = (deviceToken: string): Record<string, unknown> => {
      if (data_only === true) {
        return {
          token: deviceToken,
          data: { ...dataMap, title: String(title), body: String(body ?? "") },
          android: { priority: "high" },
        };
      }
      return {
        token: deviceToken,
        notification: { title, body },
        data: dataMap,
        android: { priority: "high" },
      };
    };

    const accessToken = await getFcmAccessToken(sa);
    const results: Array<{ ok: boolean; status: number }> = [];

    for (const { token: deviceToken } of rows ?? []) {
      try {
        const res = await fetch(
          `https://fcm.googleapis.com/v1/projects/${sa["project_id"]}/messages:send`,
          {
            method: "POST",
            headers: {
              Authorization: `Bearer ${accessToken}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({ message: buildMessage(deviceToken) }),
          },
        );
        results.push({ ok: res.ok, status: res.status });
      } catch (e) {
        results.push({ ok: false, status: -1 });
      }
    }

    return json({
      recipients,
      recipients_with_tokens: rows?.length ?? 0,
      sent: results.filter((r) => r.ok).length,
      failed: results.filter((r) => !r.ok).length,
      results,
    });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});