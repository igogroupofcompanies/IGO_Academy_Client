# Play Store release — quick reference

Full walkthrough: see the "Publishing IGO Academy to Google Play" runbook
(shared separately). This file is the short version that lives with the code.

## Blockers to clear first

1. **Bundled videos** — `assets/popular_courses/video1–4.mp4` (~257 MB) +
   `assets/categories/` (~21 MB) will push the app bundle past Google Play's
   ~200 MB limit. Move the four clips to Supabase Storage and load them by URL in
   `lib/features/courses/presentation/screens/popular_course_detail_screen.dart`
   (or use Play Asset Delivery) before building.
2. **Razorpay test keys** — the client ships `rzp_test_…`. For production:
   `supabase secrets set RAZORPAY_KEY_ID=rzp_live_… RAZORPAY_KEY_SECRET=…`,
   redeploy `create-order` + `verify-payment`, update the `razorpayKeyId`
   default in `lib/core/constants/api_constants.dart`.
3. **Privacy Policy URL** — the in-app screen is not enough; Play needs a
   publicly hosted URL for the listing and the Data safety form.
4. **Payments policy** — confirm whether course purchases must use Google Play
   Billing (digital content consumed in-app) rather than Razorpay.

## Signing

`android/app/build.gradle.kts` reads `android/key.properties` (git-ignored) and
signs the release build with it; if the file is absent it falls back to the debug
key. Set it up:

```bash
# from a folder OUTSIDE the repo
keytool -genkey -v -keystore upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
# move upload-keystore.jks into android/app/
cp android/key.properties.example android/key.properties   # then fill in real values
```

Back up the `.jks` off-machine. Losing it blocks all future updates.

## Version

`pubspec.yaml` → `version: 1.0.0+1` (name `1.0.0`, code `1`). Bump the number
after `+` on every Play upload.

## Build

```bash
flutter clean && flutter pub get
flutter build appbundle --release --dart-define=RAZORPAY_KEY_ID=rzp_live_xxxx
# -> build/app/outputs/bundle/release/app-release.aab
```

## Console (once account is verified — one-time $25)

1. All apps → Create app (IGO ACADEMY, App, Free).
2. Keep Play App Signing enabled.
3. Main store listing: icon 512², feature graphic 1024×500, ≥2 phone
   screenshots, short + full description, category Education, privacy URL.
4. App content: privacy URL, no ads, **App access** = reviewer login credentials
   (whole app is behind login — create a Supabase reviewer account), content
   rating (IARC), target audience 18+, Data safety form.
5. Closed testing track → upload the `.aab` → verify on a device.
6. Production → Create release → send for review.

## Post-launch

- Firebase not configured (`google-services.json` absent) — Analytics/FCM off,
  handled gracefully. Add it if you want background push.
- Supabase edge functions + DB are already live in production.
- Move the APITxT SMS key server-side (currently in the client).
