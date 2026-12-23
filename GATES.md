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
| G1 | 4-platform unsigned build | `bash Scripts/gate_build.sh` | macOS only |
| G2 | Airport dataset | `python3 Scripts/validate_airports.py` | Linux + macOS |
| G3 | Pure-Swift physics & timer | `swift test --package-path Packages/AviationCore` | Linux + macOS |
| G4 | Core Data / SQLite history / schema parity | `swift test --package-path Packages/CloudPersistence` | macOS CI |
| G5 | Legacy API audit | `bash Scripts/audit_legacy_apis.sh --self-test` | Linux + macOS |
| G6 | Zero placeholders | `bash Scripts/audit_placeholders.sh --self-test` | Linux + macOS |
| G7 | Accessibility & legacy device profile | `xcodebuild test -scheme JetBatuTests` | macOS only |
| G8 | Pinned snapshot & layout matrix | `xcodebuild test -scheme SnapshotTests` | macOS only |
| G9 | Personalization & icons | `python3 Scripts/audit_gates.py --gate G9` | Linux + macOS |
| G10 | Audio, haptics, strict mode, 8h Live Activity cap | `xcodebuild test` + audit | mixed |
| G11 | English-only | `python3 Scripts/audit_gates.py --gate G11` | Linux + macOS |
| G12 | Legal suite & per-target privacy manifests | `python3 Scripts/audit_gates.py --gate G12` | Linux + macOS |
| G13 | Performance budgets | `xcodebuild test` + audit | mixed |
| G14 | Failure & edge state matrix | `xcodebuild test` | macOS only |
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

Running reality, recorded rather than assumed: the GitHub macOS runner available to this repository ships Xcode
16.4. Per `CONSTITUTION.md` §3, that compiler is accepted for **development** verification (unsigned compile and
tests, M2–M5); the Xcode 27 App Store submission floor is tracked separately in `UNVERIFIED.md` and is satisfied only
by Xcode Cloud at release time. Every run logs the exact `xcodebuild -version`.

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
| *(empty — new entries require a PROGRESS.md amendment)* | — |
