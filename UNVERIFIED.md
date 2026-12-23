# Unverified Claims

Anything in this list has **not** been executed in the environment of record (Linux, no Xcode, no simulator, no
signing). Nothing here may be reported as verified, green, or done.

Environment of record: Linux 6.18 / Debian 13 x86_64, Swift 6.0.3, Python 3.12. No Apple SDK, no `xcodebuild`,
no simulator, no signing identity.

## M5/M6 status — the app now runs in a pinned simulator, and here is exactly what that proves

M5 changed the quality of the evidence: the app is **launched** on the pinned `iPhone 17 Pro` / iOS 26.5 simulator
inside the hosted test bundle, and rendered into 54 PNGs. Run 51347660104 has all sixteen automated gates PASS
(G0–G15) on Xcode 26.6.

| Now genuinely executed | Evidence |
| --- | --- |
| Onboarding, boarding pass, live cockpit, stamp, logbook and statistics rendered at 375×667, 430×932, 1024×1366 and 320×1024, baseline and AX3 | `.artifacts/g8-snapshots/*.png` (54 files) |
| Six cockpit themes rendered side by side on one screen size | same artefact directory |
| Full flight loop in a hosted test: plan → board → land → stamp → logbook → statistics | `g14-failure-matrix.json` cases |
| Mid-flight termination recovery from an identical SQLite store file | `recovery-*` cases |
| Timer drift, cockpit memory footprint, search timing on the simulator | `g13-perf.json` |
| Contrast ratios for all six themes, Reduce Motion/Transparency, Increased Contrast, Differentiate Without Color, 44 pt targets | `g7-accessibility.json` (59 checks) |
| macOS `MacRootView` fitting size at baseline and AX3, `MacSection` shortcuts, menu-bar countdown string | `g8-macos-layout.json` |

### Still not verified (blocking for release, not for code)

| Item | Why | How to close it |
| --- | --- | --- |
| iOS 16 / iPadOS 16 runtime | The runner ships only iOS 26.x runtimes; the 16.0 floor is compiled and audited but never executed | Run on an iOS 16 device or an Xcode with an iOS 16 simulator |
| Signed archive with all four targets | Everything is `CODE_SIGNING_ALLOWED=NO` | `xcodebuild archive -scheme JetBatu -destination 'generic/platform=iOS' -allowProvisioningUpdates` with the team ID, App Group and CloudKit entitlements |
| CloudKit Development → Production schema | No Developer account is connected to this environment | `CloudKit Console` → deploy `iCloud.com.jetbatu.app` schema, then verify with a signed build on two devices |
| Live Activity and Dynamic Island runtime | `Activity.request` needs a signed app; the simulator run never starts one | Signed build on an iPhone with Dynamic Island, then a long-haul flight |
| Widget installs, timelines, `widgetURL` deep links | Extensions are built and now embedded, but never installed or reloaded | Signed build, then add each widget from the gallery |
| Watch install and `WatchConnectivity` sync | The watch app has never run; the phone log shows `WCErrorCodeDeviceNotPaired` in the simulator, which is expected | Pair a watch (or run the watch simulator alongside a signed phone build) |
| Cross-process App Group (`group.com.jetbatu.shared`) | macOS uses `$(TeamIdentifierPrefix)…`, which only resolves when signed | Signed build, then write on one platform and read on the other |
| VoiceOver announcement order, real haptics, real audio output | Automated checks assert the modifiers and the audio graph, not the human experience | Hands-on device pass |
| Legacy iPhone 8 cold start < 1.2 s and < 150 MB footprint | Only a simulator measurement exists (`cockpit_memory_delta_mb` ≈ 5 MB on the runner) | Instrumented run on the target hardware |
| Xcode 27 toolchain | The runner provides Xcode 26.6; the App Store submission floor is Xcode 27 | Xcode Cloud with the latest released Xcode |
| Privacy policy / support URLs are `github.com` links | App Store Connect wants hosted URLs | Publish `Docs/` (for example GitHub Pages) and update the three URLs in `Docs/appstore/metadata.md` |

## M4 status — five targets compile, nothing has been launched

M4 is GREEN against the GitHub Actions macOS runner (run 51336090829, Xcode 26.6): 195 tests
(`AviationCore` 93, `CloudPersistence` 47, `CockpitDesign` 32, `AudioHaptics` 15, `SharedFlightState` 8) with zero
failures, and five unsigned `BUILD SUCCEEDED` results — iOS, macOS, `JetBatuWidgets`, `JetBatuWatch`,
`JetBatuWatchWidgets` — with no compiler warnings. One asset-catalog warning about the watch app icon was found and
fixed by switching the set to the lowercase `watchos` platform form.

What that proof does **not** cover:

| Item | Why it is still unverified |
| --- | --- |
| macOS `NavigationSplitView` shell, Cmd+1…4, Cmd+N, Space pause/resume | Compiled only. No window has opened, no shortcut has fired. |
| `MenuBarExtra` live countdown and its pause/resume/land items | The menu bar item has never appeared; the title is driven by a one-second `Timer` that has never ticked on screen. |
| Home/Lock Screen widgets and their timelines | Never rendered, never reloaded, `widgetURL` never followed. |
| Live Activity and Dynamic Island | `Activity.request` has never run. Activities require a signed build and a real device; the simulator path is untested too. |
| Interactive `AppIntent` widget buttons | Compiled behind `@available(iOS 17.0, macOS 14.0, *)`; the payloads they write to the app group have never been exercised. |
| watchOS app, Always-On layout, Digital Crown, haptics, `WatchConnectivity` | Never installed or run. `isLuminanceReduced` has never been observed, and no payload has crossed devices. |
| `AccessoryCircular` / `Rectangular` / `Inline` / `Corner` complications | Compiled only; no watch face has hosted them. |
| Extension embedding | The watch app and both extensions are built **standalone**. They are not embedded in the phone app bundle, so installing the app would not deliver them. This needs signing. |
| App Group state sharing across processes | The store's probe-and-fallback logic is unit-tested in one process. Real cross-process sharing needs the `group.com.jetbatu.shared` entitlement on a signed install. |
| Live Activities on iOS 16.1 | Deliberately not started there: the non-deprecated `ActivityContent` API is iOS 16.2+. The 16.1 guard exists and is audited, but 16.1 devices will show no Live Activity. |
| iPad Split View, macOS window behaviour | The universal scheme compiles for iPhone and iPad; neither has been launched. |

## M3 status — built and tested on CI, none of it run

M3 is GREEN against the GitHub Actions macOS runner (run 51327790455, Xcode 26.6): `AviationCore` 93,
`CloudPersistence` 47, `CockpitDesign` 31, `AudioHaptics` 15 tests — all 186 with 0 failures — plus unsigned
`BUILD SUCCEEDED` for the iOS Simulator and macOS schemes, with no Swift compiler warnings.

What that proof does **not** cover:

| Item | Why it is still unverified |
| --- | --- |
| Every M3 screen as a running UI | Onboarding, planner, cockpit, landing, stamp, logbook, statistics, customization, settings and the legal screens have never been rendered. Compilation is not behaviour. |
| The animated vector globe, split-flap wordmark, tear gesture, procedural stamp and passport cover | Drawn and compiled; never seen. Tear-to-board in particular has no gesture evidence. |
| The four procedural audio channels, the cabin chime and haptics | `AVAudioEngine` rendering is unit-tested for determinism and level bounds only. Nothing has been heard, and no haptic has fired. Lock-screen audio continuation (`UIBackgroundModes: audio`) is untested. |
| Local arrival notification | `ArrivalAlerts` compiles against `UserNotifications`, but no notification has been scheduled, delivered or cancelled on a device, and permission prompts have never appeared. |
| Honest Strict Mode diversion counting | Uses `scenePhase` transitions; whether real backgrounding and screen locking trigger it as intended is unobserved. |
| VoiceOver, Dynamic Type at XXXL, Reduce Motion, Reduce Transparency, Increased Contrast, Bold Text, 44 pt hit targets | Only static modifiers exist. G7 and G8 remain `UNVERIFIED`. |
| `Swift Charts` rendering | The chart compiles; no chart has been drawn. |
| iPad Split View, macOS window behaviour | Both schemes compile; neither has been launched. |
| CloudKit Dev → Production schema deploy, TestFlight upload | Not attempted; unchanged from M2. |

## CI integrity finding (M3)

The M3 work uncovered that earlier "green" macOS jobs were not trustworthy evidence for test results: the test steps
piped `swift test` into `tee` without `set -o pipefail`, so a failing suite still exited 0 and the job reported
success. Two assertions were in fact failing (`FocusPolicy.liveActivityWindow` expected value, and a chime sample
taken exactly on an 880 Hz zero crossing). Both are fixed, `pipefail` is now set on every `swift test` step, and all
four suites were re-verified from scratch. Any test count quoted in this ledger before M3 is treated as unproven.

## M2 status — built and tested on CI, with these honest limits

M2 is GREEN against the GitHub Actions macOS runner (run 51309711025, Xcode 26.6):

- `swift test --package-path Packages/CloudPersistence` → **47 tests, 0 failures**, on a temp-file SQLite store
  with persistent history, in-memory stores, a legacy-model migration, schema parity, export and wipe.
- `xcodebuild ... -scheme JetBatu -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO` →
  **BUILD SUCCEEDED**.
- `xcodebuild ... -scheme JetBatuMac -destination 'generic/platform=macOS' CODE_SIGNING_ALLOWED=NO` →
  **BUILD SUCCEEDED**.

What that proof does **not** cover:

| Item | Why it is still unverified |
| --- | --- |
| The CloudKit path itself (`NSPersistentCloudKitContainer` against the Private database) | Needs a signed build with the `iCloud.com.jetbatu.app` entitlement. Every executed test runs local-only, by design. |
| The vertical slice as a running UI | It compiles, but no simulator run has happened: no onboarding, planning, tear, cockpit, landing, stamp or logbook screen has been tapped. |
| The automatic CloudKit→local fallback | The fallback branch is exercised only when CloudKit store loading throws, which requires a signed CloudKit build. |
| Mid-flight kill recovery in the real process | `openSession()` restore is unit-tested; the actual relaunch behaviour is not. |
| iPad Split View layout | The iPad target compiles, but no iPad simulator run exists. |
| Widget, watch and watch-widget targets | Their sources arrive at M4; the targets are generated but not embedded or built. |

## Apple-only gates — never executed

| Gate | Scope | Why |
| --- | --- | --- |
| G1 | 4-platform unsigned build (`xcodebuild`, `xcodegen`) | No Xcode. `xcodegen` is not even installable here. |
| G4 | Core Data / SQLite history / schema parity | Executed by the macOS CI job, not on this host. Locally it stays `UNVERIFIED` because the gate refuses to report an Apple result it did not run. |
| G7 | Accessibility and `<3.5 GB` RAM device profile | Needs a simulator or device and Instruments. |
| G8 | Pinned-simulator snapshot and layout matrix | Needs Xcode snapshots on a pinned simulator. |
| G10 | Audio engine, haptics, strict mode, 8h Live Activity cap | The static half passes; the runtime half needs AVFAudio/CoreHaptics/ActivityKit. |
| G14 | Failure and edge state matrix | Needs CloudKit states and a simulator. |
| G13 (partial) | Cold start < 1.2 s, cockpit memory < 150 MB | Needs hardware. The search p95 budget **is** verified in release on Linux. |

## Cloud CI findings (first push)

- The GitHub Linux job is **green**: dataset validation, six auditor self-tests, the `AviationCore` suite, and the
  Linux-executable gate board all passed on a clean clone (run 51293817421, job "AviationCore + auditors (Linux)").
- The first run reported the runner image as `macos-15` with Xcode 16.4. A later run on `macos-latest` reports
  **Xcode 26.6**, which meets the development compiler floor; the App Store submission floor (Xcode 27) remains
  unverified and is satisfied only by an Xcode Cloud release build.
- The widget, watch and watch-widget targets are not yet built by CI; they need their sources at M4.

## Runtime behaviour never observed

- iOS 16.0 execution of any kind: no iOS 16 simulator was available, so "supports iOS 16" rests on the deployment
  target, `#available` guards, and the static audit only.
- VoiceOver speech order, Dynamic Type at Accessibility XXXL, Reduce Motion/Transparency, Increased Contrast, and
  44 pt hit targets have no runtime evidence; only the static accessibility gate exists.
- Haptics, the four procedural audio channels, and lock-screen audio continuation were never heard.
- CloudKit Dev → Production schema deployment, TestFlight upload, App Store review — none attempted.
- Signed builds of any kind. Every build claim in this repository refers to `CODE_SIGNING_ALLOWED=NO` compiles,
  which have not been launched.
- The iOS and macOS schemes compile (run 51327790455) but have never been launched; watchOS, the watch widget
  extension and the iOS widget extension have never been compiled at all — that is M4 work.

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
