# JetBatu — Where Focus Takes Flight

A free, ad-free, English-only, aviation-themed focus timer for **iPhone (iOS 16+), iPad, Mac, and Apple Watch**.
Plan a focus flight, tear the boarding pass, watch your route draw itself across a real map, land, collect a
procedural passport stamp, and build a logbook of everywhere your attention has been.

- No accounts. No ads. No analytics. No subscriptions. No servers.
- Your data lives on your device and in your own private iCloud.
- Simulated flights are productivity approximations and are **never** for real aviation.

## Status

| Milestone | Scope | State |
| --- | --- | --- |
| M0 | Governance, specs, self-tested audit tooling, airport dataset, icons | tracked in `PROGRESS.md` |
| M1 | `AviationCore` physics, dataset, timer | tracked in `PROGRESS.md` |
| M2 | `CloudPersistence` + vertical slice | tracked in `PROGRESS.md` |
| M3 | Cockpit UI, audio, customization | planned |
| M4 | macOS, watchOS, widgets, Live Activities | planned |
| M5 | Gates, snapshots, performance | planned |
| M6 | App Store release kit | planned |

`PROGRESS.md` is the single source of truth for milestone state. `UNVERIFIED.md` lists everything that has not
been executed on real hardware or a signed build.

## Repository Layout

```
CONSTITUTION.md        Immutable project law
GATES.md               G0–G16 acceptance gate matrix
PROGRESS.md            Milestone state and evidence index
TRACEABILITY.md        SPEC requirement -> source -> test map
UNVERIFIED.md          Honest list of unverified claims
ROADMAP_v1.1.md        Deliberately deferred work
SPEC/                  Numbered requirement specs
Scripts/               Dataset builder, icon generator, auditors (all self-testing)
Packages/AviationCore  Pure Swift physics, dataset, timer (swift test on Linux)
CloudKit/schema.ckdb   CloudKit schema mirroring the Core Data model
Docs/legal/            In-app legal HTML sources
ci_scripts/            Xcode Cloud post-clone hook
```

## Requirements

- **Linux/macOS:** Swift 6 toolchain for `Packages/AviationCore`, Python 3.11+ for scripts.
- **Apple targets:** Xcode 27 (or 26+ fallback) with `xcodegen`.

## Verification Commands

```bash
python3 Scripts/audit_gates.py --self-test
python3 Scripts/audit_gates.py
python3 Scripts/validate_airports.py --self-test
python3 Scripts/validate_airports.py
bash Scripts/audit_legacy_apis.sh --self-test
bash Scripts/audit_placeholders.sh --self-test
python3 Scripts/generate_app_icons.py --self-test
swift test --package-path Packages/AviationCore
```

Apple-framework targets build only on macOS:

```bash
xcodegen generate
xcodebuild -project JetBatu.xcodeproj -scheme JetBatu -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
```

## Regenerating the Airport Dataset

```bash
python3 Scripts/build_airports_json.py --fetch
python3 Scripts/validate_airports.py
```

`Scripts/build_airports_json.py` downloads the public-domain OurAirports CSV over HTTPS and ranks airports with
`Scripts/hub_ranks.json`. No airport coordinates in this repository were typed by hand or produced by a language
model.

## License

MIT for the source. Airport data is public domain via [OurAirports](https://ourairports.com/data/). See `LICENSE`.
