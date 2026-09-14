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

    const userClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: `Bearer ${token}` } } },
    );
    const {
      data: { user },
      error: authError,
    } = await userClient.auth.getUser(token);
    if (authError || !user) return json({ error: "LOGIN_REQUIRED" }, 401);

    const { order_id } = await req.json();
    if (!order_id) return json({ error: "ORDER_REQUIRED" }, 400);

    const { data: order, error: oErr } = await userClient
      .from("grocery_orders")
      .select("id, order_no, total, payment_method, payment_status, customer_id")
      .eq("id", order_id)
      .maybeSingle();
    if (oErr || !order) return json({ error: "ORDER_NOT_FOUND" }, 404);

    if (order.customer_id !== user.id) {
      return json({ error: "FORBIDDEN" }, 403);
    }

    if (order.payment_method !== "online") {
      return json({ error: "NOT_ONLINE_ORDER" }, 400);
    }
    if (order.payment_status !== "pending") {
      return json({ error: "ALREADY_PROCESSED" }, 400);
    }

    const amount = Math.round(Number(order.total) * 100);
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
        receipt: String(order.order_no).slice(0, 40),
        notes: { grocery_order_id: String(order_id), app: "onedistrict" },
      }),
    });
    const rpOrder = await orderRes.json();
    if (!orderRes.ok || !rpOrder.id) {
      console.error("razorpay order error", orderRes.status, rpOrder);
      return json({ error: "RAZORPAY_ORDER_FAILED" }, 502);
    }

    const { error: stampErr } = await superuser
      .from("grocery_orders")
      .update({ gateway_order_id: rpOrder.id })
      .eq("id", order_id);
    if (stampErr) {
      console.error("stamp error", stampErr);
      return json({ error: "ORDER_STAMP_FAILED" }, 500);
    }

    return json({
      order_id: rpOrder.id,
      amount_paise: amount,
      currency: rpOrder.currency ?? "INR",
      grocery_order_id: order_id,
    });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
