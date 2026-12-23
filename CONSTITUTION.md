# JetBatu Constitution v1.0

Immutable project law. Every change must comply. Amendments require an explicit entry in `PROGRESS.md`.

## 1. Identity & Zero Monetization

- Display Name: `JetBatu`. Subtitle: `Where Focus Takes Flight`.
- 100% free forever: zero StoreKit, zero paywalls, zero ads, zero subscription, zero In-App Purchase.
- Zero third-party analytics/marketing/tracking SDKs. Zero developer-hosted servers. Zero accounts.
- Data lives only on-device and in the user's own private Apple iCloud (CloudKit Private DB).

### Canonical IDs

| Artifact | Identifier |
| --- | --- |
| Main App (iOS/iPadOS/macOS) | `com.jetbatu.app` |
| Widgets & Live Activity extension | `com.jetbatu.app.widgets` |
| watchOS app (single target) | `com.jetbatu.app.watchapp` |
| watchOS WidgetKit extension | `com.jetbatu.app.watchapp.widgets` |
| CloudKit container | `iCloud.com.jetbatu.app` |
| iOS/watchOS App Group | `group.com.jetbatu.shared` |
| macOS App Group | `$(TeamIdentifierPrefix)group.com.jetbatu.shared` |

macOS App Group prefix is injected at signing time; unsigned CI builds fall back to standard `UserDefaults` without crashing.

## 2. Deployment Targets (Intentional, Option A)

iOS 16.0, iPadOS 16.0, macOS 13.0, watchOS 9.0. `#available` guards are required, expected, and audited.

## 3. Toolchain & Warning Policy

- **App Store submission floor:** Xcode 27 is required for any build that is submitted to App Store Connect. Release
  artifacts are produced by Xcode Cloud; a development build never counts as a submission build.
- **Development CI compiler floor (M2–M5):** prefer a `macos-26` runner (Xcode 26+). When the available runner only
  provides `macos-15` with Xcode 16.4, unsigned compilation and test execution on 16.4 are permitted
  (`CODE_SIGNING_ALLOWED=NO`) to verify milestone code and tests. The exact `xcodebuild -version` and
  `swift --version` always land in `.artifacts/`.
- The App Store submission requirement stays `UNVERIFIED_REQUIRES_HARDWARE_OR_SIGNING` until an Xcode 26+ Xcode Cloud
  release build exists, and it is never inferred from a development build.
- Scene lifecycle is mandatory: SwiftUI `App`/`Scene` with `UIApplicationSceneManifest`. No AppDelegate-only window lifecycle.
- Swift 5 language mode with `SWIFT_STRICT_CONCURRENCY = complete`.
- `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES` on every JetBatu-owned target. Upstream Apple SDK deprecation warnings may be allowlisted only in `GATES.md` §Warning Allowlist, with the exact warning text.

## 4. Banned / Guarded APIs

Enforced by `Scripts/audit_legacy_apis.sh` (self-tested).

Banned everywhere:
`@Observable`, `Observation`, `SwiftData`, `ClockKit`, `NSOrderedSet` and Core Data ordered relationships, `ContentUnavailableView`, `TipKit`, `ProcessInfo.processInfo.systemUptime`, two-parameter `.onChange(of:) { _, new in }`.

Banned inside `Packages/AviationCore`:
`CoreLocation`, `MapKit`, `UIKit`, `AppKit`, `SwiftUI`, `CoreData`, `CloudKit`. The package stays pure Swift + Foundation so `swift test` runs natively on Linux.

Guarded (guard text must sit above the usage):

| API family | Required guard |
| --- | --- |
| `ActivityKit`, Live Activities | `#if os(iOS)` + `if #available(iOS 16.1, *)` |
| Interactive `AppIntent` widget buttons | `if #available(iOS 17.0, macOS 14.0, watchOS 10.0, *)`, else `widgetURL` |
| `MKMapConfiguration` realistic elevation | `if #available(iOS 17.0, macOS 14.0, *)` |
| `AVAudioSession`, `UIApplication`, `UIScreen`, `UIImpactFeedbackGenerator` | `#if os(iOS)` |
| `NSApplication`, `MenuBarExtra` | `#if os(macOS)` |
| `WKInterfaceDevice` | `#if os(watchOS)` |

## 5. English-Only Policy

- Single-locale String Catalog, source language `en` only.
- All UI copy flows through typed `L10n` keys; raw UI literals are audit failures.
- Proper-noun exemption: airport and city names in `airports.json` keep native diacritics (`Zürich`, `São Paulo`) and are excluded from the audit.

## 6. Concurrency & Build Separation

- `NSManagedObject` never crosses an actor or task boundary. `context.perform` returns immutable `Sendable` DTOs.
- Linux runs `swift test --package-path Packages/AviationCore` only.
- Apple-framework targets compile and test on macOS + Xcode with `CODE_SIGNING_ALLOWED=NO`.
- CloudKit-dependent tests run against a local-only container unless `JETBATU_CLOUDKIT=1`.

## 7. Data Integrity Rules

- Airport data is fetched from public-domain OurAirports; hand-typed coordinates are forbidden.
- Flight math is pure Swift WGS-84 Vincenty with a documented Haversine fallback for near-antipodal pairs.
- Timing is monotonic: `ContinuousClock` only, plus persisted `targetEndDate` and significant-time-change reconciliation.
- No crash-only paths: every persistence failure surfaces a recoverable UI state.

## 8. Verification Law

- No milestone is GREEN without saved command output in `.artifacts/`.
- Max 3 fix iterations per failing gate; then halt with root-cause analysis in `PROGRESS.md` and `UNVERIFIED.md`.
- Anything not executed on real hardware or a real signed build is recorded in `UNVERIFIED.md` and never reported as verified.
