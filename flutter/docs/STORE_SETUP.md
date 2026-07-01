# App Store Setup — Calibration Calculator (iOS + Pro IAP)

This is the checklist to take the app from source to the App Store, including
the one-time **Pro** in-app purchase. Order matters — several steps are common
failure points.

> **Hard gate:** uploading to App Store Connect / TestFlight requires a **paid
> Apple Developer Program membership ($99/yr)**. A free Apple ID can only run
> the app on your own device for 7 days; it cannot upload.

> **🇰🇷 Korea + paid apps:** Korean residents must supply a **사업자등록번호
> (business registration number)** — or a 고유번호 — to sell **paid apps / IAP**
> (the "대한민국 세금 양식" requires it; free apps do not). **v1 therefore ships
> free**: `lib/config.dart` → `kIapEnabled = false` unlocks every Pro feature and
> removes all purchase UI, so there is no inert IAP for App Review to reject.
>
> **To monetize later:** register a 개인사업자 (sole proprietorship — free, online
> via 홈택스, ~1 day), complete the Paid Apps agreement + Korea tax form, create
> the `…pro` IAP product (§3), then set `kIapEnabled = true` and ship an update.

---

## Free v1 — minimal path (no business number, no paid agreement)

1. Paid Apps agreement / Korea tax form: **skip** (not needed for free).
2. App Store Connect → **Apps → +** → create the app (§2).
3. Pricing and Availability → **Free**.
4. Metadata + screenshots → upload build (§7) → TestFlight → submit.

The rest of this document covers the **paid** setup for when you add the IAP.

---

## 0. One-time machine setup

The iOS toolchain must be complete on the build Mac:

```bash
brew install cocoapods                 # plugin (IAP/camera/PDF) integration
xcodebuild -downloadPlatform iOS       # iOS SDK runtime + simulator
```

Verify: `xcrun simctl list runtimes` shows an iOS runtime, and
`flutter build ios --no-codesign` succeeds.

---

## 1. Apple Developer Program

1. Enrol at <https://developer.apple.com/programs/> ($99/yr). Individual
   accounts are usually approved within minutes–1 day.
2. In App Store Connect → **Agreements, Tax, and Banking**, accept the **Paid
   Applications agreement** and fill in tax/banking.
   - ⚠️ Until this agreement is *active*, `queryProductDetails` returns nothing
     and the Pro paywall shows "Store unavailable". This is the #1 IAP gotcha.
3. Apply for the **App Store Small Business Program**
   (<https://developer.apple.com/app-store/small-business-program/>) → commission
   drops from 30% to **15%** for revenue under $1M/yr.

## 2. Create the app record

- App Store Connect → **Apps → +** → New App.
- Bundle ID: **`com.leeminki.calibrationCalculator`** (already set in the Xcode
  project + `pubspec.yaml`). Register it under Certificates, Identifiers &
  Profiles first if it doesn't appear.
- Primary language, name ("Calibration Calculator"), SKU.

## 3. Create the Pro in-app purchase

- App Store Connect → your app → **In-App Purchases → +**.
- Type: **Non-Consumable** (one-time, restorable).
- **Product ID: `com.leeminki.calibrationCalculator.pro`**
  — must match `ProService.proProductId` exactly.
- Reference name: "Calibration Calculator Pro".
- Price: recommend **Tier ~ $9.99–14.99** (positions it as a documentation tool,
  not a toy calculator).
- Localized display name + description (what Pro unlocks).
- Add a review screenshot of the paywall and a short review note.
- Submit the IAP **with the first app version** (a new non-consumable must be
  reviewed alongside a build).

## 4. Signing

- Xcode → Runner target → Signing & Capabilities → check **Automatically manage
  signing**, select your Team. `DEVELOPMENT_TEAM` then populates.
- No extra entitlement is needed for StoreKit; the "In-App Purchase" capability
  is implicit once the Paid Apps agreement is active.

## 5. App Privacy (questionnaire)

The app collects **no analytics and shows no ads** (AdMob was removed). Data
handling:
- Calibration records + photos: stored **on device only**, never uploaded.
- Purchases: handled by Apple (StoreKit); we store only an unlock flag locally.

So the App Privacy answers are minimal (effectively "Data Not Collected"). You
still need a **privacy policy URL** — update the page linked from the in-app
About dialog (`kPrivacyPolicyUrl`) to state the on-device, no-ads model.

Permission strings (already in `ios/Runner/Info.plist`):
- `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`,
  `NSPhotoLibraryAddUsageDescription` — for before/after calibration photos.

## 6. Sandbox testing (before submitting)

1. App Store Connect → **Users and Access → Sandbox Testers** → create a tester.
2. On the device: Settings → Developer → Sandbox Apple Account (or sign out of
   the App Store), then run a TestFlight/dev build.
3. Verify: buy Pro → features unlock; delete & reinstall → **Restore Purchases**
   re-grants Pro. (Restore lives in the paywall sheet.)
   - For local UI testing without sandbox, debug builds expose a hidden
     "[debug] unlock without buying" button.

## 7. Build & upload

```bash
cd flutter
flutter build ipa                      # archives a signed .ipa
```

Then upload via **Transporter** (App Store Connect → "+") or Xcode → Organizer →
Distribute App. After processing: add to **TestFlight** for internal testing,
then submit the version + IAP for review.

## 8. Submission notes

- Provide screenshots (6.7" + 6.5" + iPad if supported), description, keywords,
  category (Utilities), age rating.
- In the review notes, mention Pro is a one-time unlock and how to reach the
  paywall (Sensor Tools button, or 4th saved record).
