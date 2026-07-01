/// Build-time feature flags.
library;

/// Whether the one-time **Pro** in-app purchase is active.
///
/// v1 ships **free** (Korea requires a business registration number — 사업자등록번호
/// — to sell paid apps / IAP, which isn't set up yet). While this is `false`:
///   * every Pro feature is unlocked for everyone,
///   * no paywall / "Go Pro" / Restore UI is shown,
///   * no purchase button exists (so App Review can't reject an inert IAP).
///
/// Flip to `true` once a 사업자등록번호 is registered, the Paid Apps agreement is
/// active, and the `com.leeminki.calibrationCalculator.pro` product is live in
/// App Store Connect.
const bool kIapEnabled = false;
