# Popular Courses — backend setup

The home-screen "Popular Courses" list is no longer hard-coded and the four
showcase videos are no longer bundled in the APK. The app now calls the
`popular-courses` edge function and streams the videos from Supabase storage.

Until the steps below are done the section simply hides itself (no crash, no
error) — it appears as soon as the function is live and returns rows.

## 1. Run the migration

Supabase Studio → **SQL Editor** → run
`supabase/migrations/20260829150000_popular_courses.sql`.

It creates:

- `public.popular_courses` table (+ RLS: public can read published rows)
- the public **`popular-course-videos`** storage bucket
- four seed rows (Hydroponics, Aquaculture, Agri Entrepreneur, Drip Irrigation)
  whose `video_path` is `video1.mp4` … `video4.mp4`

## 2. Upload the four videos

The originals were moved to `supabase/seed_assets/popular_courses/`.

**Studio:** Storage → `popular-course-videos` → Upload files → pick
`video1.mp4`…`video4.mp4` (keep the names).

**CLI:**

```bash
export SUPABASE_ACCESS_TOKEN=<personal access token>
cd supabase/seed_assets/popular_courses
for f in video1 video2 video3 video4; do
  supabase storage cp "$f.mp4" \
    "ss:///popular-course-videos/$f.mp4" \
    --project-ref bmrkjcxffduqdjonxvqg
done
```

(or use any S3/REST client against
`https://bmrkjcxffduqdjonxvqg.supabase.co/storage/v1/object/popular-course-videos/<file>`
with the service-role key as a Bearer token.)

## 3. Deploy the edge function

```bash
export SUPABASE_ACCESS_TOKEN=<personal access token>
supabase functions deploy popular-courses --project-ref bmrkjcxffduqdjonxvqg
```

No new secrets — it reuses `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY`.

Quick check:

```bash
curl -s https://bmrkjcxffduqdjonxvqg.supabase.co/functions/v1/popular-courses \
  -H "apikey: <anon key>" | jq '.courses[].title'
```

## 4. Admin adds a new popular course later

Insert a row into `public.popular_courses`:

| column | notes |
|---|---|
| `title`, `description`, `instructor` | shown on the card + detail screen |
| `video_path` | filename in the `popular-course-videos` bucket, **or** a full `https://` URL |
| `thumbnail_path` | file in `course-images`, or full URL, or leave null |
| `duration_label` | e.g. `10h 15m` |
| `level` | `Beginner` / `Intermediate` / `Advanced` / `All Levels` |
| `learning_points` | Postgres text array, e.g. `{"Point one","Point two"}` |
| `enquiry_category_id` | category slug the "Enroll" button deep-links to |
| `sort_order` | ascending |
| `is_published` | `true` to show it |

The app picks it up on next launch / pull-to-refresh — no app update needed.

## Why this changed

The four MP4s were ~269 MB inside the app, which is over the Play Store's 200 MB
base-APK limit. Streaming them keeps the download small and lets the team manage
the showcase without shipping a new build.
