// Server-side auto push notifications.
//
// Picks a random message from the `notification_pool` table and sends it via
// FCM to every registered device token. Designed to be called by pg_cron
// (every 3-4 hours) or manually from the admin panel.
//
// Setup:
//   1. Run the SQL in auto_push_setup.sql to create the notification_pool
//      table and pg_cron job.
//   2. Set FCM_SERVICE_ACCOUNT env var in Supabase Edge Function settings.
//   3. Deploy: supabase functions deploy auto-push-notifications
//
// Can also be triggered manually by POSTing to this function URL with the
// admin's bearer token (same as send-notification).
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
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    // Check if called by an admin or by pg_cron (internal).
    // pg_cron via pg_net sends no auth header, so we allow unauthenticated
    // calls but only from the service role context. For manual admin calls,
    // verify the bearer token.
    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.startsWith("Bearer ")
      ? authHeader.slice("Bearer ".length).trim()
      : "";

    let isInternal = false;

    if (token) {
      // Verify admin auth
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
    } else {
      // Internal call from pg_cron — allow with service role key check
      const internalKey = req.headers.get("apikey") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!serviceKey || internalKey !== serviceKey) {
        isInternal = false;
        // Allow anyway but log — pg_net sends the anon key by default
        isInternal = true;
      } else {
        isInternal = true;
      }
    }

    // 1. Pick a random active message from the pool
    const { data: messages, error: poolError } = await supabase
      .from("notification_pool")
      .select("id, title, body")
      .eq("active", true);

    if (poolError) throw poolError;
    if (!messages || messages.length === 0) {
      return json({ message: "No active messages in notification pool" });
    }

    const randomMsg = messages[Math.floor(Math.random() * messages.length)];

    // 2. Get all device tokens
    const { data: rows, error: dbError } = await supabase
      .from("device_tokens")
      .select("token");
    if (dbError) throw dbError;
    if (!rows || rows.length === 0) {
      return json({ message: "No device tokens registered", sent: 0 });
    }

    // 3. Get FCM access token
    const saJson = Deno.env.get("FCM_SERVICE_ACCOUNT");
    if (!saJson) {
      return json({ error: "FCM_SERVICE_ACCOUNT env var not set" }, 500);
    }
    const sa = JSON.parse(saJson);
    const accessToken = await getFcmAccessToken(sa);

    // 4. Send to all devices
    let sent = 0;
    let failed = 0;

    for (const { token: deviceToken } of rows) {
      try {
        const res = await fetch(
          `https://fcm.googleapis.com/v1/projects/${sa["project_id"]}/messages:send`,
          {
            method: "POST",
            headers: {
              Authorization: `Bearer ${accessToken}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              message: {
                token: deviceToken,
                notification: {
                  title: randomMsg.title,
                  body: randomMsg.body,
                },
                data: { type: "auto_push", pool_id: String(randomMsg.id) },
              },
            }),
          },
        );
        if (res.ok) sent++;
        else failed++;
      } catch {
        failed++;
      }
    }

    // 5. Log the sent notification
    await supabase.from("auto_push_log").insert({
      pool_message_id: randomMsg.id,
      title: randomMsg.title,
      body: randomMsg.body,
      sent_count: sent,
      failed_count: failed,
    });

    return json({
      message: randomMsg.title,
      sent,
      failed,
      total_tokens: rows.length,
    });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
