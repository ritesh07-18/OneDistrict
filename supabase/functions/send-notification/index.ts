// Sends a Firebase Cloud Messaging push to every stored device token.
//
// Triggered by the admin app (NotificationSenderScreen) after it inserts a
// row into the `notifications` table.
//
// Setup:
//   1. Firebase Console > Project settings > Service accounts >
//      "Generate new private key" -> download the JSON.
//   2. In Supabase Dashboard > Edge Functions > `send-notification` > Edit,
//      add env var:
//        FCM_SERVICE_ACCOUNT = <the full downloaded JSON as a single line>
//   3. Deploy: supabase functions deploy send-notification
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
    // Only the admin is allowed to broadcast. The app's client attaches the
    // caller's JWT as `Authorization: Bearer <token>` automatically, so we can
    // verify it server-side. Without this, anyone with the function URL could
    // push-spam every registered device.
    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.startsWith("Bearer ")
      ? authHeader.slice("Bearer ".length).trim()
      : "";

    if (!token) {
      return json({ error: "Unauthorized: missing bearer token" }, 401);
    }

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

    const { title, body, data } = await req.json();
    if (!title) {
      return json({ error: "title is required" }, 400);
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
      .select("token");
    if (dbError) throw dbError;

    const accessToken = await getFcmAccessToken(sa);
    const results: Array<{ ok: boolean; status: number }> = [];

    for (const { token: deviceToken } of rows ?? []) {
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
              notification: { title, body },
              data: typeof data === "object" && data !== null ? data : {},
            },
          }),
        },
      );
      results.push({ ok: res.ok, status: res.status });
    }

    return json({ total: results.length, results });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
