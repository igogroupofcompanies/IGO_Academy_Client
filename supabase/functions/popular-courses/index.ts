// Supabase Edge Function: popular-courses
// Returns the published "Popular Courses" shown on the app home screen.
// Video / thumbnail paths stored in the `popular_courses` table are resolved to
// public URLs here so the client never has to know bucket names.
//
// Request  (GET, public — anon apikey is enough):  no body
// Response (200):  { courses: [ { id, title, instructor, description, videoUrl,
//                    thumbnailUrl, durationLabel, level, learningPoints,
//                    rating, lessonCount, enquiryCategoryId } ] }

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { corsHeaders, jsonResponse } from "../_shared/cors.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const VIDEO_BUCKET = "popular-course-videos";
const IMAGE_BUCKET = "course-images";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "GET") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const admin = createClient(SUPABASE_URL, SERVICE_ROLE);

    const { data, error } = await admin
      .from("popular_courses")
      .select(
        "id, title, instructor, description, video_path, thumbnail_path, " +
          "duration_label, level, learning_points, rating, lesson_count, " +
          "enquiry_category_id, sort_order",
      )
      .eq("is_published", true)
      .order("sort_order", { ascending: true });

    if (error) return jsonResponse({ error: error.message }, 500);

    const resolve = (bucket: string, value: string | null): string | null => {
      const v = (value ?? "").trim();
      if (!v) return null;
      if (v.startsWith("http://") || v.startsWith("https://")) return v;
      const path = v.startsWith("/") ? v.slice(1) : v;
      return admin.storage.from(bucket).getPublicUrl(path).data.publicUrl;
    };

    const courses = (data ?? []).map((row) => ({
      id: row.id,
      title: row.title,
      instructor: row.instructor ?? "IGO Academy",
      description: row.description ?? "",
      videoUrl: resolve(VIDEO_BUCKET, row.video_path),
      thumbnailUrl: resolve(IMAGE_BUCKET, row.thumbnail_path),
      durationLabel: row.duration_label ?? "",
      level: row.level ?? "All Levels",
      learningPoints: Array.isArray(row.learning_points)
        ? row.learning_points
        : [],
      rating: row.rating != null ? Number(row.rating) : null,
      lessonCount: row.lesson_count ?? 0,
      enquiryCategoryId: row.enquiry_category_id ?? null,
    }));

    return jsonResponse({ courses });
  } catch (e) {
    return jsonResponse({ error: String(e) }, 500);
  }
});
