# Roadmap v1.1 — Deliberately Deferred

These capabilities are **out of scope for v1.0** by decision, not by omission. Nothing here is stubbed, referenced,
or half-built in the v1.0 codebase: the point of deferring is a clean 1.0, not a lying one.

## 1. Crew Flights (shared focus sessions)

Deferred because it changes the sync model, not just the UI.

- Dual-store configuration: `NSPersistentCloudKitContainer` with a Private **and** a Shared store in one stack.
- `CKSharingSupported` in the app entitlement set; the share URL flow through `CKShare` acceptance.
- Scene-based share acceptance: `scene(_:willConnectTo:options:)` handling `CKShareMetadata` before the first
  render, plus the SwiftUI `onOpenURL` fallback.
- Participant presence, per-crew stamps, and the conflict policy for concurrent landings.
- Privacy policy and Data & iCloud Transparency rewrites: shared records leave the private database, so the current
  "only you can ever read this" guarantee must be restated precisely.
- New gate work: a shared-store parity test and a two-account simulator matrix.

## 2. Shortcuts / Siri Actions (partially landed)

**Shipped in v1.0 (M4):** interactive widget buttons — `PauseFocusIntent` and `ResumeFocusIntent` behind
`@available(iOS 17.0, macOS 14.0, *)`, with `widgetURL` deep links on every OS version as the fallback.

**Still deferred:**

- A "Start a Focus Flight" action with `AppIntent` + `AppShortcutsProvider`.
- Siri phrases, parameterised origin/destination entities, and an intent-driven timer start that respects an
  in-progress flight.
- Intents on watchOS 10+ surfaces.

## 3. Apple-native diagnostic collection (`MetricKit`)

Deferred because a local-only collector has no value until there is a stable field population, and because adding
`MetricKit` changes the privacy-manifest story.

- `MXMetricManager` subscriber storing payloads on device only, never uploaded.
- A Settings → Diagnostics viewer that can export a payload the user chooses to share.
- Privacy manifest and privacy-policy updates covering the new API usage.

## 4. Smaller items that belong with the above

- Live Activity refresh beyond the 8-hour cap (requires the user to reopen the app by design; revisit if a public
  API changes this).
- Additional watch complications and a Mac menu-bar mini-cockpit.
- Localisation beyond English. The single-locale `en` String Catalog is a v1.0 invariant, not a limitation to fix
  quietly; any second locale is a deliberate policy change to `CONSTITUTION.md` §5.
- Real-device best-effort Dock icon theming on macOS beyond `NSApplication.applicationIconImage`.
