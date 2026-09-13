// razorpay-create-order
//
// Steps:
//   1. Authenticates the caller (JWT).
//   2. Verifies the booking belongs to the caller, is still pending and the
//      event has Razorpay enabled.
//   3. Creates a REAL Razorpay Order with the amount read from the bookings
//      row (NEVER trusted from the client).
//   4. Stamps `gateway_order_id` on the booking (service-role RPC).
//   5. Returns `order_id` so the app can open the Razorpay checkout.
//
// Secrets (set in Supabase Dashboard > Edge Functions > razorpay-create-order):
//   RAZORPAY_KEY_ID     (publishable)
//   RAZORPAY_KEY_SECRET (server secret — never shipped to the app)
//
// Deploy: supabase functions deploy razorpay-create-order --no-verify-jwt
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

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const keyId = Deno.env.get("RAZORPAY_KEY_ID") ?? "";
  const keySecret = Deno.env.get("RAZORPAY_KEY_SECRET") ?? "";
  if (!keyId || !keySecret) {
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

    // Per-user client: RLS guarantees the booking belongs to the caller.
    const userClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: `Bearer ${token}` } } },
    );
    const { data: { user }, error: authError } =
      await userClient.auth.getUser(token);
    if (authError || !user) return json({ error: "LOGIN_REQUIRED" }, 401);

    const { booking_id } = await req.json();
    if (!booking_id) return json({ error: "BOOKING_REQUIRED" }, 400);

    const { data: booking, error: bErr } = await userClient
      .from("bookings")
      .select(
        "id, booking_no, total_amount, payment_status, booking_status, payment_method, event_id",
      )
      .eq("id", booking_id)
      .maybeSingle();
    if (bErr || !booking) return json({ error: "BOOKING_NOT_FOUND" }, 404);
    if (booking.payment_method !== "gateway") {
      return json({ error: "INVALID_PAYMENT_METHOD" }, 400);
    }
    if (booking.payment_status !== "pending") {
      return json({ error: `INVALID_PAYMENT_STATUS:${booking.payment_status}` }, 400);
    }
    if (booking.booking_status !== "pending") {
      return json({ error: `INVALID_BOOKING_STATUS:${booking.booking_status}` }, 400);
    }

    // Event must have Razorpay switched on.
    const { data: ps } = await userClient
      .from("event_payment_settings")
      .select("gateway_enabled, gateway_provider")
      .eq("event_id", booking.event_id)
      .maybeSingle();
    if (!(ps?.gateway_enabled === true) || ps?.gateway_provider !== "razorpay") {
      return json({ error: "GATEWAY_NOT_ENABLED" }, 400);
    }

    const amount = Math.round(Number(booking.total_amount) * 100); // paise
    if (!Number.isFinite(amount) || amount <= 0) {
      return json({ error: "INVALID_AMOUNT" }, 400);
    }

    const orderRes = await fetch("https://api.razorpay.com/v1/orders", {
      method: "POST",
      headers: {
        Authorization: "Basic " + btoa(`${keyId}:${keySecret}`),
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        amount,
        currency: "INR",
        receipt: String(booking.booking_no).slice(0, 40),
        notes: {
          booking_id: booking_id,
          app: "onedistrict",
        },
      }),
    });
    const order = await orderRes.json();
    if (!orderRes.ok || !order.id) {
      console.error("razorpay order error", orderRes.status, order);
      return json({ error: "RAZORPAY_ORDER_FAILED" }, 502);
    }

    // Stamp the order on the booking so `razorpay-verify` can bind them.
    const { error: stampErr } = await superuser.rpc("event_gateway_register_order", {
      p_booking_id: booking_id,
      p_order_id: order.id,
    });
    if (stampErr) {
      console.error("stamp error", stampErr);
      return json({ error: "ORDER_STAMP_FAILED" }, 500);
    }

    return json({
      order_id: order.id,
      amount_paise: amount,
      currency: order.currency ?? "INR",
      booking_id: booking_id,
    });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});