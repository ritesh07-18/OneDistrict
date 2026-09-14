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

    const { razorpay_order_id, razorpay_payment_id, razorpay_signature } =
      await req.json();
    if (!razorpay_order_id || !razorpay_payment_id || !razorpay_signature) {
      return json({ error: "MISSING_PARAMS" }, 400);
    }

    // Verify HMAC
    const encoder = new TextEncoder();
    const key = await crypto.subtle.importKey(
      "raw",
      encoder.encode(keySecret),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"],
    );
    const payload = encoder.encode(`${razorpay_order_id}|${razorpay_payment_id}`);
    const sigBuf = await crypto.subtle.sign("HMAC", key, payload);
    const expected = Array.from(new Uint8Array(sigBuf))
      .map((b) => b.toString(16).padStart(2, "0"))
      .join("");

    if (expected !== razorpay_signature) {
      return json({ error: "SIGNATURE_MISMATCH" }, 400);
    }

    // Find the grocery order by gateway_order_id
    const { data: order, error: oErr } = await superuser
      .from("grocery_orders")
      .select("id, payment_status, customer_id, status")
      .eq("gateway_order_id", razorpay_order_id)
      .maybeSingle();
    if (oErr || !order) return json({ error: "ORDER_NOT_FOUND" }, 404);

    if (order.customer_id !== user.id) {
      return json({ error: "FORBIDDEN" }, 403);
    }

    if (order.payment_status === "paid") {
      return json({ ok: true, payment_status: "paid" });
    }

    // Mark as paid and (for AWAITING_PAYMENT orders) forward to the store.
    const { data: confirmRes, error: payErr } = await superuser.rpc(
      "grocery_confirm_online_payment",
      {
        p_order_id: order.id,
        p_payment_id: razorpay_payment_id,
        p_signature: razorpay_signature,
      },
    );
    if (payErr) {
      console.error("payment confirm error", payErr);
      return json({ error: "PAYMENT_UPDATE_FAILED" }, 500);
    }

    return json({
      ok: true,
      payment_status: "paid",
      status: (confirmRes as Record<string, unknown> | null)?.["status"] ??
        order.status,
    });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
