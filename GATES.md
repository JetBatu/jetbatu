# JetBatu Acceptance Gates (G0 – G16)

Every gate is executed by `Scripts/audit_gates.py`, which writes machine-readable results to
`.artifacts/gates-report.json` and a human log per gate to `.artifacts/<gate>-*.log`.

Status vocabulary (exactly three values):

| Status | Meaning |
| --- | --- |
| `PASS` | Executed in this environment and every assertion held. |
| `FAIL` | Executed and at least one assertion failed. |
| `UNVERIFIED_REQUIRES_HARDWARE_OR_SIGNING` | Cannot be executed here (needs Apple hardware, Xcode, a simulator, or signing). Blocking for release, not reported as passing. |

A gate is never reported `PASS` on the strength of file presence alone when an executable check exists.

## Gate Matrix

| Gate | Name | Command | Environment |
| --- | --- | --- | --- |
| G0 | Repo hygiene + auditor self-tests | `python3 Scripts/audit_gates.py --gate G0` | Linux + macOS |
| G1 | 4-platform unsigned build | five `xcodebuild ... build` logs + `xcodegen generate` | macOS only |
| G2 | Airport dataset | `python3 Scripts/validate_airports.py` | Linux + macOS |
| G3 | Pure-Swift physics & timer | `swift test --package-path Packages/AviationCore` | Linux + macOS |
| G4 | Core Data / SQLite history / schema parity | `swift test --package-path Packages/CloudPersistence` | macOS CI |
| G5 | Legacy API audit | `bash Scripts/audit_legacy_apis.sh --self-test` | Linux + macOS |
| G6 | Zero placeholders | `bash Scripts/audit_placeholders.sh --self-test` | Linux + macOS |
| G7 | Accessibility & legacy device profile | `xcodebuild test -scheme JetBatu -only-testing:JetBatuTests/AccessibilityProfileTests` → `g7-accessibility.json` | macOS only |
| G8 | Pinned snapshot & layout matrix | `xcodebuild test -scheme JetBatu -only-testing:JetBatuTests/SnapshotMatrixTests` + `JetBatuMacTests/MacLayoutTests` → `g8-*.json` + PNGs | macOS only |
| G9 | Personalization & icons | `python3 Scripts/audit_gates.py --gate G9` | Linux + macOS |
| G10 | Audio, haptics, strict mode, 8h Live Activity cap | `xcodebuild test` + audit | mixed |
| G11 | English-only | `python3 Scripts/audit_gates.py --gate G11` | Linux + macOS |
| G12 | Legal suite & per-target privacy manifests | `python3 Scripts/audit_gates.py --gate G12` | Linux + macOS |
| G13 | Performance budgets | `swift test -c release --filter AirportSearchTests` (1 ms search p95, authoritative) + `PerformanceBudgetTests` → `g13-perf.json` (drift, memory, debug ceiling) | mixed |
| G14 | Failure & edge state matrix | `xcodebuild test -only-testing:JetBatuTests/FailureMatrixTests` → `g14-failure-matrix.json` | macOS only |
| G15 | Traceability | `python3 Scripts/audit_gates.py --gate G15` | Linux + macOS |
| G16 | App Store release kit | `python3 Scripts/audit_gates.py --gate G16` | Linux + macOS |

`audit_gates.py` classifies Apple-only gates as `UNVERIFIED_REQUIRES_HARDWARE_OR_SIGNING` whenever
`sys.platform != "darwin"`, and records the reason verbatim in the report. It never silently skips.

## G1 Build Matrix

| Destination | SDK | Signature |
| --- | --- | --- |
| iOS 16.0 simulator | iphonesimulator | `CODE_SIGNING_ALLOWED=NO` |
| iPadOS 16.0 simulator | iphonesimulator | `CODE_SIGNING_ALLOWED=NO` |
| macOS 13.0 | macosx | `CODE_SIGNING_ALLOWED=NO` |
| watchOS 9.0 simulator | watchsimulator | `CODE_SIGNING_ALLOWED=NO` |
| `JetBatuWidgets` extension | iphonesimulator | `CODE_SIGNING_ALLOWED=NO` |
| `JetBatuWatchWidgets` extension | watchsimulator | `CODE_SIGNING_ALLOWED=NO` |

Running reality, recorded rather than assumed: the GitHub `macos-latest` runner available to this repository ships
**Xcode 26.6 (17F113) with Swift 6.3.3**, which clears the 26+ development floor in `CONSTITUTION.md` §3. The Xcode 27
App Store submission floor is tracked separately in `UNVERIFIED.md` and is satisfied only by Xcode Cloud at release
time. Every run logs the exact `xcodebuild -version` and `swift --version`.

`gate_g1` reports `PASS` only when all five build logs exist, each contains `BUILD SUCCEEDED`, and none of them
carries a `.swift:<line>:<column>: warning:` diagnostic. The single allow-listed notice is the unchanged
`appintentsmetadataprocessor` line listed under *Warning Allowlist*.

G1 proves compilation only. Runtime behaviour on iOS 16 requires a real iOS 16 simulator or device and is
tracked in `UNVERIFIED.md` until executed.

## Auditor Self-Test Contract

Each of the following must exit non-zero on a deliberately broken fixture and zero on a clean fixture:

- `Scripts/audit_legacy_apis.sh --self-test`
- `Scripts/audit_placeholders.sh --self-test`
- `Scripts/validate_airports.py --self-test`
- `Scripts/audit_gates.py --self-test`
- `Scripts/generate_app_icons.py --self-test`
- `Scripts/build_airports_json.py --self-test`

## Warning Allowlist

Only upstream Apple SDK deprecation warnings attributable to SDK headers may be listed here. JetBatu-owned
warning text is never allowlisted.

| Warning text | Reason |
| --- | --- |
| `appintentsmetadataprocessor[...] warning: Metadata extraction skipped. No AppIntents.framework dependency found.` | Emitted by Apple's own metadata tool for targets that link no `AppIntents` framework; it is not a compiler diagnostic and cannot be fixed in source. Confirmed unchanged across runs 51337302233, 51338731085 and the M5 runs. |

## Performance Budget Split (Gate 13)

The constitution sets the search budget at **p95 < 1 ms**. That number is only meaningful on an optimised build, so
gate 13 enforces it twice, with distinct roles:

| Measurement | Where it runs | Ceiling | Role |
| --- | --- | --- | --- |
| Release search p95 | `swift test -c release --filter AirportSearchTests` on the runner (`search p95 X ms` is printed into `.artifacts/g13-search-performance.log`) | **1 ms** | the authoritative budget |
| Debug search p95 | hosted `JetBatuTests.PerformanceBudgetTests` in the simulator | 4 ms | regression ceiling only, because a debug simulator build is not an optimised build |
| Timer drift | hosted `PerformanceBudgetTests` | 1 s | monotonic `ContinuousClock` drift |
| Cockpit memory delta | hosted `PerformanceBudgetTests` | 150 MB | lightweight-profile footprint |
| Legacy cold start | real iPhone 8 | 1.2 s | hardware-only, tracked in `UNVERIFIED.md` |

## Pinned Simulator Destinations (Gate 8)

The runner image is inspected on every run (`xcrun simctl list runtimes`, `xcrun simctl list devices available`,
`xcodebuild -showsdks` → `.artifacts/sim-runtimes.log`, `.artifacts/sim-devices.log`, `.artifacts/sdks.log`) and the
gate 8 destinations are pinned to the exact device names and runtimes recorded there. No `OS=latest`, no
`platform=iOS Simulator,name=...` without an OS.

| Pin | Value | Why |
| --- | --- | --- |
| iOS simulator | `iPhone 17 Pro`, runtime `iOS 26.5` (23F77), SDK `iphonesimulator26.5` | Newest runtime present on the runner; the SDK the project compiles against |
| macOS | `platform=macOS`, runner macOS 26.x, Xcode 26.6 | Hosts `JetBatuMacTests` |
| Rendered phone layouts | synthetic `375x667`, `430x932` | The runner ships **no** iPhone SE device, so compact 4.7" and large-phone geometry is rendered at those exact point sizes inside the pinned simulator instead of depending on a device that does not exist |
| Rendered iPad layouts | synthetic `1024x1366`, `320x1024` | Regular width and 1/3 narrow Split View width |

Rendering is deterministic: the snapshot fixtures force the `legacy` `DevicePerformanceProfile`, so the map is drawn
by `DeterministicMapView` (`Canvas`) and never waits for network map tiles. Every PNG is uploaded with the run.
