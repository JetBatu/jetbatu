# SPEC 05 — Legal, Privacy & Release Compliance

## In-App Legal Suite

`Settings → Legal & Compliance` contains exactly five destinations, each also present as HTML in `Docs/legal/`.

| ID | Requirement |
| --- | --- |
| REQ-LEGAL-001 | Privacy Policy screen and `Docs/legal/privacy.html`: zero third-party tracking, zero ads, zero developer servers; data lives on device and in the user's private iCloud; templates require counsel review before commercial release. |
| REQ-LEGAL-002 | Terms of Use & Aviation Safety Disclaimer screen and `Docs/legal/terms.html`: durations, routes, and altitudes are productivity approximations and must never be used for real aviation. |
| REQ-LEGAL-003 | Data & iCloud Transparency (App Store Guideline 5.1.1) screen and `Docs/legal/data-transparency.html`: sync status, entity counts, Export My Data as JSON and CSV, and double-confirmed Delete All Data (Local & iCloud). |
| REQ-LEGAL-004 | Open-Source Licenses & Attributions screen and `Docs/legal/licenses.html`: public-domain OurAirports plus Apple framework attribution. |
| REQ-LEGAL-005 | About & Support screen and `Docs/legal/about.html`: version, build, and an opt-in diagnostic copy action. |
| REQ-LEGAL-006 | The aviation safety disclaimer appears in the disclaimer screen and in the app's onboarding-accessible help, not buried only in HTML. |

## Privacy Manifests

| ID | Requirement |
| --- | --- |
| REQ-LEGAL-010 | Every target ships its own `PrivacyInfo.xcprivacy`: app, widgets, watch app, watch widgets. |
| REQ-LEGAL-011 | `CA92.1` (standard `UserDefaults`) is declared where the target reads standard defaults. |
| REQ-LEGAL-012 | `1C8F.1` (App Group `UserDefaults`) is declared where the target reads the shared group. |
| REQ-LEGAL-013 | `35F9.1` is absent everywhere, because `systemUptime` is banned. |
| REQ-LEGAL-014 | No tracking domains and no tracking data types are declared; `NSPrivacyTracking` is `false`. |
| REQ-LEGAL-015 | `ITSAppUsesNonExemptEncryption` is `NO` in every `Info.plist`. |

## English-Only

| ID | Requirement |
| --- | --- |
| REQ-LEGAL-020 | `Localizable.xcstrings` declares a single locale, source language `en`. |
| REQ-LEGAL-021 | UI copy is routed through typed `L10n` keys; unlocalized UI string literals fail G11 except in `airports.json`. |

## Release Kit

| ID | Requirement |
| --- | --- |
| REQ-LEGAL-030 | `Docs/appstore/` holds metadata, keywords, privacy nutrition label guide, review notes, and a TestFlight versioning guide. |
| REQ-LEGAL-031 | `ExportOptions.plist` template exists and contains no real team identifier or credential. |
| REQ-LEGAL-032 | `ci_scripts/ci_post_clone.sh` is executable and performs a clean, network-safe setup. |

## Secrets

| ID | Requirement |
| --- | --- |
| REQ-LEGAL-040 | No secret, token, key, certificate, or provisioning profile is committed anywhere in the repository. |
