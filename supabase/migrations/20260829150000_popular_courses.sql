-- Popular courses: move the four bundled showcase videos into Supabase so the
-- admin can manage them and the app streams them instead of shipping ~269 MB of
-- assets inside the APK.
--
-- Run this in the Supabase SQL Editor (or via `supabase db push`).

-- 1. Catalogue table -------------------------------------------------------
create table if not exists public.popular_courses (
  id                 uuid primary key default gen_random_uuid(),
  title              text not null,
  slug               text unique,
  instructor         text        default 'IGO Academy',
  description        text,
  -- Path inside the `popular-course-videos` bucket, or a full https URL.
  video_path         text,
  -- Path inside the `course-images` bucket, or a full https URL. Optional.
  thumbnail_path     text,
  duration_label     text,
  level              text        default 'All Levels',
  learning_points    text[]      default '{}',
  rating             numeric(2,1) default 4.8,
  lesson_count       integer     default 0,
  -- Category slug used for the "Enroll / Enquiry" button deep link.
  enquiry_category_id text,
  sort_order         integer     default 0,
  is_published       boolean     default true,
  created_at         timestamptz default now(),
  updated_at         timestamptz default now()
);

create index if not exists popular_courses_published_order_idx
  on public.popular_courses (is_published, sort_order);

alter table public.popular_courses enable row level security;

drop policy if exists "popular_courses public read" on public.popular_courses;
create policy "popular_courses public read"
  on public.popular_courses
  for select
  using (is_published);

-- keep updated_at fresh
create or replace function public.touch_popular_courses_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

drop trigger if exists popular_courses_touch_updated_at on public.popular_courses;
create trigger popular_courses_touch_updated_at
  before update on public.popular_courses
  for each row execute function public.touch_popular_courses_updated_at();

-- 2. Public storage bucket for the videos ---------------------------------
insert into storage.buckets (id, name, public)
values ('popular-course-videos', 'popular-course-videos', true)
on conflict (id) do update set public = true;

-- 3. Seed the four existing showcase courses -----------------------------
--    video_path points at files you upload to the bucket with these names
--    (see PLAY_STORE_REPORT / POPULAR_COURSES_SETUP for the upload command).
insert into public.popular_courses
  (title, slug, instructor, description, video_path, duration_label, level,
   learning_points, rating, lesson_count, enquiry_category_id, sort_order)
values
  ('Hydroponics Training', 'hydroponics-training', 'John Instructor',
   'Master the art of growing plants without soil using nutrient-rich water. This course covers everything from setting up your first system to harvesting fresh produce.',
   'video1.mp4', '12h 30m', 'Beginner',
   array['Understand different hydroponic systems','Learn nutrient management','Setup lighting and climate control'],
   4.8, 24, 'hydroponics', 1),
  ('Aquaculture & Fish Farming', 'aquaculture-fish-farming', 'John Instructor',
   'Dive into modern fish farming techniques. Learn how to maintain water quality, manage feeding, and run a profitable aquaculture business.',
   'video2.mp4', '15h 00m', 'Intermediate',
   array['Water quality management','Fish health and feeding','Commercial scale operations'],
   4.8, 24, 'aquaculture', 2),
  ('Agri Entrepreneur Masterclass', 'agri-entrepreneur-masterclass', 'John Instructor',
   'Turn your agricultural skills into a thriving business. Learn marketing, supply chain management, and business planning tailored for agriculture.',
   'video3.mp4', '8h 45m', 'All Levels',
   array['Business planning & strategy','Market research and sales','Supply chain logistics'],
   4.8, 24, 'agri_entrepreneur', 3),
  ('Drip Irrigation & Farm Eng.', 'drip-irrigation-farm-eng', 'John Instructor',
   'Optimize water usage and increase yield with advanced drip irrigation. Learn the engineering principles behind modern farm irrigation systems.',
   'video4.mp4', '10h 15m', 'Advanced',
   array['System design and installation','Water pressure and flow rates','Maintenance and troubleshooting'],
   4.8, 24, 'drip_irrigation', 4)
on conflict (slug) do nothing;
