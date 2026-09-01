# Payments & offer pricing — backend setup

The Flutter app side is **done**: course-detail shows the offer price + "Buy now",
`PaymentScreen` runs the Razorpay checkout, and it verifies + enrolls server-side.
It only needs the backend wired up.

## 1. Run the database migration

Supabase Studio → **SQL Editor** → paste and run
`supabase/migrations/20260829120000_offers_and_payments.sql`.

It adds:

- `courses.offer_price` (numeric) and `courses.offer_ends_at` (timestamptz)
- `public.payments` ledger table + RLS (users read their own; writes are edge-function only)
- adds `notifications` to the realtime publication

## 2. Razorpay keys

Test keys are already in hand (from `rzp-key.csv`):

| | |
|---|---|
| Key Id | `rzp_test_TV6V6I0JzKFq5w` |
| Key Secret | `<RAZORPAY_TEST_KEY_SECRET>` |

The Key Id is baked into `api_constants.dart` as the fallback. The Key Secret must
**only** go into the edge-function secrets below — never the app.
For go-live, generate `rzp_live_…` keys in the Razorpay dashboard and swap both.

## 3. Deploy the edge functions

> The Supabase CLI on this machine is logged into a different account that does
> **not** own project `bmrkjcxffduqdjonxvqg`, and the Supabase MCP is scoped to
> another project — so this step must be run by you with an account that owns the
> project (or via the dashboard, see 3b).

### 3a. CLI

```bash
supabase login            # account that owns bmrkjcxffduqdjonxvqg
supabase link --project-ref bmrkjcxffduqdjonxvqg

supabase secrets set RAZORPAY_KEY_ID=rzp_test_TV6V6I0JzKFq5w
supabase secrets set RAZORPAY_KEY_SECRET=<RAZORPAY_TEST_KEY_SECRET>
# SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided automatically.

supabase functions deploy create-order
supabase functions deploy verify-payment
```

### 3b. Dashboard (no CLI)

1. **Edge Functions → Secrets** → add `RAZORPAY_KEY_ID` = `rzp_test_TV6V6I0JzKFq5w`
   and `RAZORPAY_KEY_SECRET` = `<RAZORPAY_TEST_KEY_SECRET>`.
2. **Edge Functions → Deploy a new function** → name `create-order`, paste
   `supabase/functions/create-order/index.ts` (and set `_shared/cors.ts`).
   Repeat for `verify-payment`.
3. Both functions keep "Verify JWT" **on**.

The app calls:

- `POST /functions/v1/create-order`  → `{ course_id }` → `{ order_id, amount, currency, key_id }`
- `POST /functions/v1/verify-payment` → `{ razorpay_order_id, razorpay_payment_id, razorpay_signature }` → `{ success: true }`

(URLs are in `lib/core/constants/api_constants.dart`.)

## 4. App build

Nothing required — `create-order` returns `key_id`, so the client uses that.
Optionally pin it at build time:

```bash
flutter run --dart-define=RAZORPAY_KEY_ID=rzp_test_xxxxxxxx
```

## 5. Setting an offer (admin)

Set `courses.offer_price` (< `price`) and optionally `courses.offer_ends_at`.
The app reads it live — no deploy needed. Clear `offer_price` to remove the offer.

## How the money flow is protected

- The **price is never sent by the client**. `create-order` reads it from the
  `courses` row and computes the payable amount.
- The **Key Secret** lives only in edge-function secrets.
- `verify-payment` recomputes the Razorpay HMAC signature; a mismatch marks the
  payment `failed` and grants nothing.
- Enrollment is created only after a verified payment; `verify-payment` is
  idempotent (safe to retry).

## Test cards (Razorpay test mode)

- Card `4111 1111 1111 1111`, any future expiry, any CVV, any name.
- UPI success: `success@razorpay`.
