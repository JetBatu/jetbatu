# Unverified Claims

Anything in this list has **not** been executed in the environment of record (Linux, no Xcode, no simulator, no
signing). Nothing here may be reported as verified, green, or done.

Environment of record: Linux 6.18 / Debian 13 x86_64, Swift 6.0.3, Python 3.12. No Apple SDK, no `xcodebuild`,
no simulator, no signing identity.

## Blocking for M2 — CloudPersistence and the vertical slice

| Item | Why it is unverified | What proves it |
| --- | --- | --- |
| Programmatic `NSManagedObjectModel` (`CDPilotProfile`, `CDStudySubject`, `CDFlightSession`, `CDPassportStamp`) | `CoreData` / `CloudKit` do not exist on Linux, so the package cannot even compile here | `xcodebuild test -scheme CloudPersistence` on macOS |
| Local-only fallback when CloudKit entitlements are absent | Requires a signed or unsigned Apple build to launch | Launch with `JETBATU_LOCAL_ONLY=1` on macOS/iOS simulator |
| Temp-file SQLite persistent-history test | `NSPersistentHistoryTracking` needs a real SQLite store inside Apple's Core Data | `CloudPersistenceTests` on macOS |
| Model ↔ `CloudKit/schema.ckdb` 1:1 parity test | Needs the model instantiated at runtime | Parity test target on macOS |
| JSON/CSV export and double-confirmed delete-all | Needs Core Data and the CloudKit client | `CloudPersistenceTests` + manual run |
| iOS vertical slice: Plan → Board → Fly → Land → Stamp → Logbook | Needs SwiftUI + a simulator | Manual run on an iOS 16 simulator |
| Mid-flight kill recovery | Needs a real process lifecycle | Manual run on device/simulator |

M2 is recorded as **BLOCKED**, not done. Gate G4 reports `UNVERIFIED_REQUIRES_HARDWARE_OR_SIGNING` when the sources
exist on a non-Apple host and `FAIL` while the sources are absent, so it can never read as green from here.

## Apple-only gates — never executed

| Gate | Scope | Why |
| --- | --- | --- |
| G1 | 4-platform unsigned build (`xcodebuild`, `xcodegen`) | No Xcode. `xcodegen` is not even installable here. |
| G4 | Core Data / SQLite history / schema parity | Apple frameworks only. |
| G7 | Accessibility and `<3.5 GB` RAM device profile | Needs a simulator or device and Instruments. |
| G8 | Pinned-simulator snapshot and layout matrix | Needs Xcode snapshots on a pinned simulator. |
| G10 | Audio engine, haptics, strict mode, 8h Live Activity cap | Needs AVFAudio/CoreHaptics/ActivityKit runtime. |
| G14 | Failure and edge state matrix | Needs CloudKit states and a simulator. |
| G13 (partial) | Cold start < 1.2 s, cockpit memory < 150 MB | Needs hardware. The search p95 budget **is** verified in release on Linux. |

## Cloud CI findings (first push)

- The GitHub Linux job is **green**: dataset validation, six auditor self-tests, the `AviationCore` suite, and the
  Linux-executable gate board all passed on a clean clone (run 51293817421, job "AviationCore + auditors (Linux)").
- The macOS runner image (`macos-15`) ships **Xcode 16.4**, which is *below* the pinned Xcode 27 floor in
  `CONSTITUTION.md` §3. The Apple build job therefore records `G1 UNVERIFIED: runner Xcode 16.4 < 26` and does not
  fabricate a build result. G1 becomes attemptable only on a runner image with Xcode 26 or newer.
- The job also skips until `App/`, `Widgets/`, `Watch/`, or `WatchWidgets/` contain Swift sources, which is the M2/M3
  deliverable. It is wired to start building automatically the moment those sources are committed.

## Runtime behaviour never observed

- iOS 16.0 execution of any kind: no iOS 16 simulator was available, so "supports iOS 16" rests on the deployment
  target, `#available` guards, and the static audit only.
- VoiceOver speech order, Dynamic Type at Accessibility XXXL, Reduce Motion/Transparency, Increased Contrast, and
  44 pt hit targets have no runtime evidence; only the static accessibility gate exists.
- Haptics, the four procedural audio channels, and lock-screen audio continuation were never heard.
- CloudKit Dev → Production schema deployment, TestFlight upload, App Store review — none attempted.
- Signed builds of any kind. Every build claim in this repository refers to `CODE_SIGNING_ALLOWED=NO` compiles,
  which have not been run either (see G1).
- watchOS and macOS targets have never been compiled; `project.yml` describes intent, not a proven build.

## Dataset caveats

- `airports.json` was generated from a single OurAirports snapshot at M0. Upstream data changes over time; the
  committed SHA-256 pins exactly what was validated.
- Three hub codes (FRU, KIV, DIQ) were dropped from `Scripts/hub_ranks.json` because OurAirports carries no IATA
  record for them. They are not in the dataset and no substitute was invented.

## Tooling caveats

- `Scripts/audit_legacy_apis.sh` approximates `#available` guards with a 25-line look-back window; only `#if os(...)`
  guards are analysed with a true preprocessor stack. A `#available` guard placed further than 25 lines above its
  API would be reported as a violation (a false positive, never a false pass for the platform guards).
- Snapshot and layout gates have no implementation yet; G8 fails closed on macOS too until they exist.
