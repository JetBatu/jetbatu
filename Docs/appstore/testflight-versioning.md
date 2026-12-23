# JetBatu — TestFlight and Versioning Guide

## Identifiers

| Target | Bundle ID | Notes |
| --- | --- | --- |
| iOS / iPadOS / macOS app | `com.jetbatu.app` | One bundle ID, three platforms (macOS is a separate Xcode target named `JetBatuMac`). |
| Widgets / Live Activity extension | `com.jetbatu.app.widgets` | Embedded in the iOS app. |
| watchOS app | `com.jetbatu.app.watchapp` | Companions the iOS app. |
| watchOS widget extension | `com.jetbatu.app.watchapp.widgets` | Embedded in the watchOS app. |
| CloudKit container | `iCloud.com.jetbatu.app` | Private database. |
| App Group | `group.com.jetbatu.shared` | iOS/watchOS. macOS uses `$(TeamIdentifierPrefix)group.com.jetbatu.shared`. |

## Version and build numbers

`project.yml` holds the single source of truth:

- `MARKETING_VERSION` = `1.0` — the user-visible version (`CFBundleShortVersionString`).
- `CURRENT_PROJECT_VERSION` = `1` — the build number (`CFBundleVersion`).

For each TestFlight upload, increment **only** `CURRENT_PROJECT_VERSION` (`1` → `2` → `3`). App Store Connect rejects a
build number that was already uploaded for the same `CFBundleShortVersionString`, and all four targets must carry the
same build number or Apple's validation fails with "bundle version mismatch".

Release runbook:

1. Update `project.yml`: `CURRENT_PROJECT_VERSION: "<next>"` (and `MARKETING_VERSION` only for a new public version).
2. `xcodegen generate`
3. `xcodebuild archive -project JetBatu.xcodeproj -scheme JetBatu -destination 'generic/platform=iOS' -archivePath build/JetBatu.xcarchive -allowProvisioningUpdates`
4. `xcodebuild -exportArchive -archivePath build/JetBatu.xcarchive -exportOptionsPlist ExportOptions.plist -exportPath build/export -allowProvisioningUpdates`
5. Upload with Xcode Organizer or `xcrun altool --upload-app -f build/export/JetBatu.ipa --type ios --apiKey <key> --apiIssuer <issuer>`.
6. Repeat steps 3–5 for the macOS scheme (`JetBatuMac`, `-destination 'generic/platform=macOS'`) when shipping the Mac
   build on the Mac App Store.

## Xcode Cloud

`ci_scripts/ci_post_clone.sh` runs after checkout and before the first build. It logs the toolchain, installs xcodegen
when it is missing, regenerates the project, and verifies the bundled dataset so a Cloud build never ships a stale
`airports.json`.

Recommended workflow configuration:

| Setting | Value |
| --- | --- |
| Workflow | `JetBatu Release` |
| Environment | Latest released Xcode (26 or newer; Xcode 27 once Apple ships it) |
| Start condition | Tag `v*` or manual |
| Actions | Build (iOS), Archive (iOS), Test (`JetBatuTests`) |
| Distribution | TestFlight internal testers, then App Store |

## Gate evidence for a TestFlight build

An unsigned GitHub Actions run proves compilation and logic only. Before TestFlight, the following must exist in the
local, signed run and are listed in `UNVERIFIED.md`: four-target signing with the App Group and CloudKit entitlements,
a successful `CloudKit Console` schema deployment from Development to Production, and TestFlight processing without
ITMS warnings.
