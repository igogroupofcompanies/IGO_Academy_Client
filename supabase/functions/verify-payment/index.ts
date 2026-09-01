// Supabase Edge Function: verify-payment
// Verifies the Razorpay signature server-side, marks the payment paid, and
// grants course access (enrollment).
//
// Request  (POST, user JWT):
//   { razorpay_order_id, razorpay_payment_id, razorpay_signature }
// Response (200):  { success: true }

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { createHmac } from "node:crypto";
import { corsHeaders, jsonResponse } from "../_shared/cors.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const RZP_KEY_SECRET = Deno.env.get("RAZORPAY_KEY_SECRET")!;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const admin = createClient(SUPABASE_URL, SERVICE_ROLE);

    const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
    const { data: auth } = await admin.auth.getUser(jwt);
    if (!auth?.user) return jsonResponse({ error: "Not authenticated" }, 401);
    const user = auth.user;

    const {
      razorpay_order_id,
      razorpay_payment_id,
      razorpay_signature,
    } = await req.json().catch(() => ({}));

    if (!razorpay_order_id || !razorpay_payment_id || !razorpay_signature) {
      return jsonResponse({ error: "Missing payment fields" }, 400);
    }

    // HMAC-SHA256(order_id + "|" + payment_id, key_secret)
    const expected = createHmac("sha256", RZP_KEY_SECRET)
      .update(`${razorpay_order_id}|${razorpay_payment_id}`)
      .digest("hex");

    if (expected !== razorpay_signature) {
      await admin
        .from("payments")
        .update({ status: "failed" })
        .eq("razorpay_order_id", razorpay_order_id);
      return jsonResponse({ error: "Payment could not be verified" }, 400);
    }

    const { data: pay } = await admin
      .from("payments")
      .select("id, user_id, course_id, status")
      .eq("razorpay_order_id", razorpay_order_id)
      .single();

    if (!pay || pay.user_id !== user.id) {
      return jsonResponse({ error: "Order not found" }, 404);
    }
    if (pay.status === "paid") return jsonResponse({ success: true }); // idempotent

    await admin
      .from("payments")
      .update({
        status: "paid",
        razorpay_payment_id,
        razorpay_signature,
        paid_at: new Date().toISOString(),
      })
      .eq("id", pay.id);

    // Grant access.
    await admin.from("enrollments").upsert(
      {
        user_id: pay.user_id,
        course_id: pay.course_id,
        status: "active",
        enrolled_at: new Date().toISOString(),
      },
      { onConflict: "user_id,course_id" },
    );

    // Best-effort confirmation notification.
    try {
      await admin.from("notifications").insert({
        user_id: pay.user_id,
        title: "Enrollment confirmed",
        body: "Your payment was successful — your course is ready. Happy learning!",
        type: "courseUpdate",
        target_id: pay.course_id,
      });
    } catch (_) {
      // notifications table / realtime not critical to the payment
    }

    return jsonResponse({ success: true });
  } catch (e) {
    return jsonResponse({ error: String(e) }, 500);
  }
});
