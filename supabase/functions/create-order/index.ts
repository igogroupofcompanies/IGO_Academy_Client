// Supabase Edge Function: create-order
// Creates a Razorpay order for a paid course. The PRICE IS DECIDED HERE from
// the courses table — the client never sends an amount.
//
// Request  (POST, user JWT in Authorization header):  { "course_id": "<uuid>" }
// Response (200):  { order_id, amount (paise), currency, key_id }

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { corsHeaders, jsonResponse } from "../_shared/cors.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const RZP_KEY_ID = Deno.env.get("RAZORPAY_KEY_ID")!;
const RZP_KEY_SECRET = Deno.env.get("RAZORPAY_KEY_SECRET")!;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const admin = createClient(SUPABASE_URL, SERVICE_ROLE);

    const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
    const { data: auth, error: authErr } = await admin.auth.getUser(jwt);
    if (authErr || !auth?.user) return jsonResponse({ error: "Not authenticated" }, 401);
    const user = auth.user;

    const { course_id } = await req.json().catch(() => ({}));
    if (!course_id) return jsonResponse({ error: "course_id is required" }, 400);

    const { data: course, error: cErr } = await admin
      .from("courses")
      .select("id, title, price, offer_price, offer_ends_at, is_free, status")
      .eq("id", course_id)
      .single();
    if (cErr || !course) return jsonResponse({ error: "Course not found" }, 404);
    if (course.is_free) return jsonResponse({ error: "This course is free" }, 400);
    if (course.status !== "published") {
      return jsonResponse({ error: "Course is not available" }, 400);
    }

    // Server-side price resolution (mirrors CourseModel.effectivePrice).
    const now = Date.now();
    const offerActive =
      course.offer_price != null &&
      course.price != null &&
      Number(course.offer_price) < Number(course.price) &&
      (course.offer_ends_at == null ||
        new Date(course.offer_ends_at).getTime() > now);
    const rupees = Number(offerActive ? course.offer_price : course.price);
    if (!(rupees > 0)) return jsonResponse({ error: "Invalid course price" }, 400);
    const amountPaise = Math.round(rupees * 100);

    // Already enrolled? Don't let them pay twice.
    const { data: existing } = await admin
      .from("enrollments")
      .select("id")
      .eq("user_id", user.id)
      .eq("course_id", course_id)
      .maybeSingle();
    if (existing) return jsonResponse({ error: "You already have this course" }, 409);

    // Create the Razorpay order.
    const rzpRes = await fetch("https://api.razorpay.com/v1/orders", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: "Basic " + btoa(`${RZP_KEY_ID}:${RZP_KEY_SECRET}`),
      },
      body: JSON.stringify({
        amount: amountPaise,
        currency: "INR",
        receipt: `c_${course_id}`.slice(0, 40),
        notes: { course_id, user_id: user.id },
      }),
    });
    const order = await rzpRes.json();
    if (!rzpRes.ok || !order?.id) {
      return jsonResponse(
        { error: order?.error?.description ?? "Could not create the order" },
        502,
      );
    }

    // Record it as pending.
    await admin.from("payments").insert({
      user_id: user.id,
      course_id,
      razorpay_order_id: order.id,
      amount: rupees,
      currency: "INR",
      status: "created",
    });

    return jsonResponse({
      order_id: order.id,
      amount: amountPaise,
      currency: "INR",
      key_id: RZP_KEY_ID,
    });
  } catch (e) {
    return jsonResponse({ error: String(e) }, 500);
  }
});
