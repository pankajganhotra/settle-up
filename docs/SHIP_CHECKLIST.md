# settle_up — Ship Checklist (Google Play + App Store)

Status snapshot (2026-10-20): v1.2.3-pre.3+4 · 65 Dart files · ~10.5k LOC · Firebase backend · all 6 platforms wired · **no monetization** · 3 test files.

Target: first public release on **Google Play** (fastest, cheapest). iOS second.

---

## 0. Blockers found in repo (fix first)

- [ ] **`lib/firebase_options.dart` missing** — run `flutterfire configure`. App won't build a clean release without it (or confirm it's generated at build time).
- [x] **No `android/key.properties` + keystore** — signing config in `build.gradle.kts` reads these but they don't exist. See §3.
- [ ] **Release minify OFF** — `isMinifyEnabled = false`, `isShrinkResources = false`. Turn on for smaller APK/AAB + basic obfuscation (add ProGuard keep rules for Firebase/Flutter).
- [ ] **No SHA fingerprints in Firebase** — `google-services.json` has 0 Android OAuth clients. Phone OTP (Play Integrity) can fail in release. Add upload-key SHA-1/SHA-256 (`keytool -list -v -keystore android/settleup-keystore.jks`) **and** Play App Signing SHA-1/SHA-256 (Play Console → Test and release → App integrity) in Firebase → Project settings → Android app, then re-download `google-services.json` and rebuild.
- [ ] **README is Flutter default placeholder** — rewrite before making repo public.
- [ ] **Firestore security rules review** — `firestore.rules` must deny cross-user reads/writes. Audit before launch (money data).

---

## 1. Pre-launch engineering

- [x] Version `1.0.0+5` (versionCode 5, above any earlier upload).
- [ ] `flutter analyze` clean, `dart format` applied.
- [x] `flutter test` green. Current coverage thin (3 files) — add tests for split math + settlement balance (correctness = trust for a money app).
- [ ] Crash/analytics: add `firebase_crashlytics` + `firebase_analytics`.
- [x] Release builds silence `debugPrint` (logs contained user ids). Prod Firebase project: `settle-up-fb6a2`.
- [x] App icon (`flutter_launcher_icons`, source in `assets/branding/`) — adaptive Android + iOS + web + macOS. Splash still default.
- [ ] Deep-link / invite flow tested (group invites, ghost-user claim).
- [ ] Offline + error states (no-network, Firestore permission-denied) handled gracefully.

## 2. Legal / policy (mandatory for Play)

- [x] **Privacy policy** hosted at a public URL (app collects email, names, financial-adjacent balances). Required.
- [ ] **Data safety form** in Play Console — declare: phone number, name, photo (optional), financial info (expenses/balances, user-entered), contacts-like data entered about others (ghost users: name + phone), FCM device ids. No ads, no analytics SDK. Data encrypted in transit; deletion available in-app.
- [x] Account **deletion** flow in-app + deletion URL — Google now requires for accounts. Done: Settings → Delete Account + `onAuthUserDeleted` function (deploy functions!). Deletion URL for Play: privacy policy page.
- [x] Terms of Service page.
- [ ] If adding payments later: comply with Play billing policy.

## 3. Android release build

- [x] Generate upload keystore:
      `keytool -genkey -v -keystore ~/settleup-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
- [x] Create `android/key.properties` (gitignored — verify it's in `.gitignore`):
      ```
      storePassword=...
      keyPassword=...
      keyAlias=upload
      storeFile=/absolute/path/settleup-upload.jks
      ```
- [ ] Build appbundle: `flutter build appbundle --release`
- [ ] Test the release AAB on a real device via internal testing track before production.
- [ ] Enable **Play App Signing** (let Google manage the final signing key).

## 4. Play Console setup

- [ ] Developer account ($25 one-time).
- [ ] New app → package `in.co.thevibecoder.settleup`.
- [ ] Store listing: title, short desc, full desc, 2+ phone screenshots, feature graphic (1024×500), app icon (512×512).
- [ ] Content rating questionnaire.
- [ ] Target audience + ads declaration.
- [ ] Upload AAB → **Internal testing** → then Closed → Production.

## 5. iOS (phase 2)

- [ ] Apple Developer account ($99/yr).
- [ ] Bundle id, signing in Xcode, `flutter build ipa`.
- [ ] App Store Connect listing + privacy nutrition labels.
- [ ] TestFlight before review.

---

## 6. Monetization (none today — pick before earnings matter)

For an expense-splitter, realistic options ranked:

1. **Freemium + in-app purchase** (`in_app_purchase` pkg) — free core, paid "Pro": unlimited groups, receipt scan, export CSV/PDF, recurring expenses, charts. Best fit; users pay for utility.
2. **Subscription** (monthly/yearly Pro) — same gates, recurring revenue. Higher churn risk for a utility app.
3. **Ads** (`google_mobile_ads`) — banner on list screens. Low revenue, hurts UX on a finance app. Use only as free-tier nudge.
4. **One-time unlock** — single "remove limits" purchase. Simple, lower LTV.

Recommendation: ship **free first** to get installs + reviews, add IAP "Pro" tier in v1.1 once you see which features users hit limits on.

---

## 7. Launch-day

- [ ] Monitor Crashlytics + Firestore usage/quotas (cost control).
- [ ] Respond to first reviews fast (ranking signal).
- [ ] Set Firestore budget alert — a bug in a money app can spike reads.
