// razorpay-verify
//
// Verifies the Razorpay payment callback signature server-side and — only if
// the signature is genuinely valid — atomically confirms the booking via the
// service-role-only `event_gateway_confirm` RPC. The amount is taken from the
// booking row, never from the client.
//
// Signature check: HMAC-SHA256( order_id | "|" | payment_id, RAZORPAY_KEY_SECRET )
//
// Secrets (set in Supabase Dashboard > Edge Functions > razorpay-verify):
//   RAZORPAY_KEY_ID / RAZORPAY_KEY_SECRET
//
// Deploy: supabase functions deploy razorpay-verify --no-verify-jwt
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { serve } from "https://deno.land/std@0.177.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

async function hmacSha256Hex(secret: string, data: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(data),
  );
  return [...new Uint8Array(sig)]
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (!Deno.env.get("RAZORPAY_KEY_SECRET")) {
    return json({ error: "RAZORPAY_CREDENTIALS_NOT_CONFIGURED" }, 500);
  }

  const superuser = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  try {
    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.startsWith("Bearer ")
      ? authHeader.slice("Bearer ".length).trim()
      : "";
    if (!token) return json({ error: "LOGIN_REQUIRED" }, 401);

    const userClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: `Bearer ${token}` } } },
    );
    const { data: { user }, error: authError } =
      await userClient.auth.getUser(token);
    if (authError || !user) return json({ error: "LOGIN_REQUIRED" }, 401);

    const body = await req.json();
    const bookingId = String(body.booking_id ?? "");
    const orderId = String(body.razorpay_order_id ?? "");
    const paymentId = String(body.razorpay_payment_id ?? "");
    const signature = String(body.razorpay_signature ?? "").toLowerCase();
    if (!bookingId || !orderId || !paymentId || !signature) {
      return json({ error: "MISSING_RAZORPAY_FIELDS" }, 400);
    }

    const { data: booking, error: bErr } = await userClient
      .from("bookings")
      .select(
        "id, booking_no, total_amount, payment_status, booking_status, payment_method, gateway_order_id",
      )
      .eq("id", bookingId)
      .maybeSingle();
    if (bErr || !booking) return json({ error: "BOOKING_NOT_FOUND" }, 404);

    // Bind the order to the booking (must match unless never stamped).
    if (
      booking.gateway_order_id &&
      booking.gateway_order_id !== "" &&
      booking.gateway_order_id !== orderId
    ) {
      return json({ error: "ORDER_MISMATCH" }, 400);
    }
    if (booking.payment_status !== "pending") {
      return json({ error: "ALREADY_PROCESSED" }, 400);
    }
    if (booking.payment_method !== "gateway") {
      return json({ error: "INVALID_PAYMENT_METHOD" }, 400);
    }

    // Server-side signature verification — this is the security boundary.
    const expected = await hmacSha256Hex(
      Deno.env.get("RAZORPAY_KEY_SECRET")!,
      `${orderId}|${paymentId}`,
    );
    if (!safeEqual(signature, expected)) {
      return json({ error: "SIGNATURE_MISMATCH" }, 401);
    }

    const amount = Number(booking.total_amount);

    const { data: res, error: confirmErr } = await superuser.rpc(
      "event_gateway_confirm",
      {
        p_booking_id: bookingId,
        p_order_id: orderId,
        p_payment_id: paymentId,
        p_signature: signature,
        p_amount: amount,
      },
    );
    if (confirmErr) {
      console.error("confirm error", confirmErr);
      return json({ error: "CONFIRM_FAILED" }, 500);
    }

    return json({
      ok: true,
      booking_id: bookingId,
      booking_status: "confirmed",
      payment_status: "verified",
      razorpay: res,
    });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});