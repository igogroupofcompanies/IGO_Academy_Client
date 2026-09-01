-- Assessments + Cloze (fill-in-the-blank) question support.
--
-- The Flutter client references public.assessments but the table was never
-- created in this project (only assessment_submissions exists). This migration
-- creates it and documents the questions JSON shape, which now covers cloze
-- alongside the existing MCQ / true-false / descriptive types.
--
-- Run in Supabase Studio -> SQL Editor.  Safe to run more than once.

-- 1. Assessments -----------------------------------------------------------
create table if not exists public.assessments (
  id            uuid primary key default gen_random_uuid(),
  course_id     uuid not null references public.courses(id) on delete cascade,
  title         text not null,
  description   text,
  -- Array of question objects. Each element:
  --   {
  --     "id": "q1",
  --     "type": "mcq" | "true_false" | "cloze" | "descriptive",
  --     "text": "... question / passage ...",
  --     "order": 1,
  --     "points": 2,                 -- total marks for the question
  --     "negative_marks": 0,         -- optional; per-question, split across blanks for cloze
  --     "explanation": "...",        -- optional
  --
  --     -- mcq / true_false:
  --     "options": ["A", "B", "C", "D"],
  --     "correct_answer": "B",
  --
  --     -- cloze:  put ______  (2+ underscores) or {{b1}} tokens in "text"
  --     "blanks": [
  --       { "id": "b1", "position": 1, "case_sensitive": false,
  --         "correct_answers": ["Widgets", "widget"] },
  --       { "id": "b2", "position": 2, "case_sensitive": false,
  --         "correct_answers": ["Dart"] }
  --     ]
  --   }
  questions     jsonb not null default '[]'::jsonb,
  max_score     integer default 100,
  pass_score    integer default 60,
  max_attempts  integer default 1,
  timer_mins    integer,
  is_published  boolean default false,
  created_at    timestamptz default now(),
  updated_at    timestamptz default now()
);

create index if not exists assessments_course_published_idx
  on public.assessments (course_id, is_published);

alter table public.assessments enable row level security;

-- Learners read published assessments; all writes are admin / service-role only.
drop policy if exists "assessments: read published" on public.assessments;
create policy "assessments: read published"
  on public.assessments for select
  to authenticated
  using (is_published = true);

create or replace function public.touch_assessments_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;

drop trigger if exists assessments_touch_updated_at on public.assessments;
create trigger assessments_touch_updated_at
  before update on public.assessments
  for each row execute function public.touch_assessments_updated_at();

-- 2. assessment_submissions — extra scoring columns ----------------------
-- (table already exists; add the marks breakdown the client now sends)
alter table public.assessment_submissions
  add column if not exists earned_marks numeric(8,2),
  add column if not exists total_marks  numeric(8,2);

-- Make sure a learner can read/insert their own submissions.
alter table public.assessment_submissions enable row level security;

drop policy if exists "submissions: read own" on public.assessment_submissions;
create policy "submissions: read own"
  on public.assessment_submissions for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "submissions: insert own" on public.assessment_submissions;
create policy "submissions: insert own"
  on public.assessment_submissions for insert
  to authenticated
  with check (auth.uid() = user_id);

-- 3. Example row (optional — delete if not wanted) ----------------------
-- insert into public.assessments (course_id, title, is_published, pass_score, questions)
-- values (
--   '<course-uuid>', 'Sample Assessment', true, 50,
--   '[
--     {
--       "id":"q1","type":"mcq","order":1,"points":1,
--       "text":"Flutter is developed by which company?",
--       "options":["Google","Meta","Microsoft","Amazon"],
--       "correct_answer":"Google"
--     },
--     {
--       "id":"q2","type":"cloze","order":2,"points":2,
--       "text":"Flutter uses ______ for UI development and ______ as its programming language.",
--       "blanks":[
--         {"id":"b1","position":1,"case_sensitive":false,"correct_answers":["Widgets","widget"]},
--         {"id":"b2","position":2,"case_sensitive":false,"correct_answers":["Dart"]}
--       ],
--       "explanation":"Flutter builds UIs from widgets; the language is Dart."
--     }
--   ]'::jsonb
-- );
