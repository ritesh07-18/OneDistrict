import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { serve } from "https://deno.land/std@0.177.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const ADMIN_EMAIL = "7398500509@onedistrict.app";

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

    const { data: order, error: oErr } = await superuser
      .from("grocery_orders")
      .select(
        "id, store_id, payment_status, payment_method, gateway_payment_id, refund_status, refund_amount, refunded_amount, refund_id",
      )
      .eq("id", order_id)
      .maybeSingle();
    if (oErr || !order) return json({ error: "ORDER_NOT_FOUND" }, 404);

    // Only the owning store (or an admin) may trigger a refund.
    const { data: shop } = await superuser
      .from("grocery_shops")
      .select("store_owner_id")
      .eq("id", order.store_id)
      .maybeSingle();
    const isAdmin = (user.email ?? "") === ADMIN_EMAIL ||
      (user.app_metadata as Record<string, unknown> | null)?.["is_admin"] ===
        true;
    if (!isAdmin && shop?.store_owner_id !== user.id) {
      return json({ error: "FORBIDDEN" }, 403);
    }

    // Incremental: refund only what has not been refunded yet. This is safe to
    // call repeatedly and after additional item rejections.
    const due = Number(order.refund_amount ?? 0);
    const done = Number(order.refunded_amount ?? 0);
    const delta = Math.round((due - done) * 100);
    if (due <= 0 || delta <= 0) {
      return json({
        ok: true,
        refund_status: order.refund_status,
        refund_id: order.refund_id,
        already_refunded: true,
      });
    }
    if (order.payment_status !== "paid" || !order.gateway_payment_id) {
      return json({ error: "PAYMENT_NOT_CAPTURED" }, 400);
    }

    const refundRes = await fetch(
      `https://api.razorpay.com/v1/payments/${order.gateway_payment_id}/refund`,
      {
        method: "POST",
        headers: {
          Authorization: "Basic " + btoa(`${keyId}:${keySecret}`),
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          amount: delta,
          speed: "normal",
          notes: {
            grocery_order_id: String(order_id),
            reason: "item_out_of_stock",
            app: "onedistrict",
          },
        }),
      },
    );
    const refund = await refundRes.json();
    if (!refundRes.ok || !refund.id) {
      console.error("razorpay refund error", refundRes.status, refund);
      await superuser.rpc("grocery_mark_refund", {
        p_order_id: order_id,
        p_status: "failed",
      });
      return json({ error: "RAZORPAY_REFUND_FAILED" }, 502);
    }

    const { data: markRes, error: markErr } = await superuser.rpc(
      "grocery_mark_refund",
      {
        p_order_id: order_id,
        p_status: "processed",
        p_refund_id: String(refund.id),
        p_amount: delta / 100,
      },
    );
    if (markErr) {
      console.error("mark refund error", markErr);
      return json({ error: "REFUND_RECORD_FAILED" }, 500);
    }

    return json({
      ok: true,
      refund_status: (markRes as Record<string, unknown> | null)?.[
        "refund_status"
      ] ?? "processed",
      refund_id: refund.id,
      amount_paise: delta,
    });
  } catch (e) {
    return json({ error: (e as Error).message }, 500);
  }
});
