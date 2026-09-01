-- ============================================================
-- IGO Academy — offer pricing + Razorpay payments
-- Run this in Supabase Studio → SQL Editor (or `supabase db push`).
-- ============================================================

-- 1. Time-limited offer price on courses -----------------------
alter table public.courses
  add column if not exists offer_price   numeric(10,2),
  add column if not exists offer_ends_at timestamptz;

comment on column public.courses.offer_price is
  'Admin-set discounted price (rupees). When set, below price, and offer_ends_at is null or in the future, the app shows this as the live price.';
comment on column public.courses.offer_ends_at is
  'When the offer_price stops applying. Null = no expiry.';

-- 2. Payments ledger -----------------------------------------
create table if not exists public.payments (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null references auth.users(id) on delete cascade,
  course_id           uuid not null references public.courses(id) on delete cascade,
  razorpay_order_id   text not null unique,
  razorpay_payment_id text unique,
  razorpay_signature  text,
  amount              numeric(10,2) not null,          -- rupees the user paid
  currency            text not null default 'INR',
  status              text not null default 'created'
                        check (status in ('created', 'paid', 'failed')),
  created_at          timestamptz not null default now(),
  paid_at             timestamptz
);

create index if not exists idx_payments_user   on public.payments(user_id);
create index if not exists idx_payments_course  on public.payments(course_id);

alter table public.payments enable row level security;

-- Learners can read their own payment history. All writes come from the
-- edge functions using the service-role key (which bypasses RLS), so no
-- insert/update policy is granted to end users.
drop policy if exists "payments: read own" on public.payments;
create policy "payments: read own"
  on public.payments for select
  using (auth.uid() = user_id);

-- 3. Realtime (so the in-app notification list updates live) --
-- Safe to run repeatedly.
do $$
begin
  execute 'alter publication supabase_realtime add table public.notifications';
exception when duplicate_object then null;
end $$;
