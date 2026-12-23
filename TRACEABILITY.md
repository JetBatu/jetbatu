# Traceability Matrix

Every requirement in `SPEC/` maps to a source file and a verifying check. Status vocabulary:

| Status | Meaning |
| --- | --- |
| `verified` | Implemented and executed in this environment; see `.artifacts/` for output. |
| `partial: ...` | Part of the requirement is real, the remainder is scheduled for the named milestone. |
| `planned — Mn` | Not implemented yet; the milestone that owns it is named. |

A row is never marked `verified` without an executed check behind it.

Total requirements: **123**.

| Requirement | Spec | Source | Verifying check | Status |
| --- | --- | --- | --- | --- |
| REQ-UX-001 | 01-ux.md | `App/RootView.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — 5 tagged scenes with a persistent Skip; no runtime run |
| REQ-UX-002 | 01-ux.md | `App/OnboardingGlobe.swift`, `Packages/CockpitDesign/Sources/CockpitDesign/SplitFlapText.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — rotation never observed at runtime |
| REQ-UX-003 | 01-ux.md | `App/RootView.swift` | `unsigned iOS + macOS build (run 51336090829)` | built — callsign plus all five covers in onboarding scene 2 |
| REQ-UX-004 | 01-ux.md | `App/AppEnvironment.swift`, `App/RootView.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — 6 region-grouped hub lists |
| REQ-UX-005 | 01-ux.md | `App/RootView.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — 6 themes plus up to 5 starter tags persisted via `replaceStudySubjects` |
| REQ-UX-006 | 01-ux.md | `App/ArrivalAlerts.swift`, `App/RootView.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — permission only on an explicit tap; pass tears to board |
| REQ-UX-007 | 01-ux.md | `App/AppEnvironment.swift`, `App/ScreensLibrary.swift` | `unsigned iOS + macOS build (run 51336090829)` | built — Skip defaults persist and Settings edits callsign and home base |
| REQ-UX-010 | 01-ux.md | `App/RootView.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — stage router enforces the loop order and keeps an active session |
| REQ-UX-011 | 01-ux.md | `App/ScreensPlanner.swift`, `Packages/CockpitDesign/Sources/CockpitDesign/BoardingPassView.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — `board()` refuses a second session while one is active |
| REQ-UX-012 | 01-ux.md | `App/ScreensCockpit.swift` | `unsigned iOS build (run 51336090829)` | partial: explicit Land plus menu-bar/space pause-resume; zero-countdown auto-staging still not wired |
| REQ-UX-013 | 01-ux.md | `App/AppEnvironment.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — a failed stamp save keeps `landedSession` and offers retry |
| REQ-UX-014 | 01-ux.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified: newest-first query |
| REQ-UX-020 | 01-ux.md | `Packages/CockpitDesign/Sources/CockpitDesign/Theme.swift` | `Packages/CockpitDesign/Tests/CockpitDesignTests/CockpitDesignTests.swift` | verified: all 6 cases asserted |
| REQ-UX-021 | 01-ux.md | `App/AppEnvironment.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — palette resolves `systemAuto` from the live `ColorScheme` |
| REQ-UX-022 | 01-ux.md | `Packages/CockpitDesign/Sources/CockpitDesign/Customization.swift` | `Packages/CockpitDesign/Tests/CockpitDesignTests/CockpitDesignTests.swift` | verified: 5 covers, 4 inks, 4 silhouettes asserted |
| REQ-UX-023 | 01-ux.md | `App/AppEnvironment.swift`, `App/Assets.xcassets` | `Scripts/audit_gates.py --gate G9` | partial: 4 iOS variants via `setAlternateIconName`; macOS Dock iconning absent |
| REQ-UX-024 | 01-ux.md | `App/AppEnvironment.swift`, `App/PhoneWatchSync.swift` | `Build iOS + watchOS (run 51336090829)` | partial: choices persist and the flight snapshot syncs; theme/profile mirroring is not sent yet |
| REQ-UX-030 | 01-ux.md | `App/RootView.swift`, `App/ScreensLibrary.swift`, `App/MacRootView.swift` | `unsigned iOS + macOS build (run 51336090829)` | partial: static 44 pt frames only; hit targets never measured |
| REQ-UX-031 | 01-ux.md | `Packages/CockpitDesign/Sources/CockpitDesign/BoardingPassView.swift` | `unsigned iOS + macOS build (run 51327790455)` | partial: labels and boarding action present; no VoiceOver run |
| REQ-UX-032 | 01-ux.md | `App/RootView.swift`, `App/ScreensCockpit.swift`, `App/ScreensLibrary.swift`, `Packages/CockpitDesign/Sources/CockpitDesign/BoardingPassView.swift` | `unsigned iOS + macOS build (run 51336090829)` | built — `ViewThatFits` fallbacks in all four areas; measured layout still pending G8 |
| REQ-UX-033 | 01-ux.md | `Packages/CockpitDesign/Sources/CockpitDesign/MapSurface.swift` | `unsigned iOS + macOS build (run 51336090829)` | built — globe, split-flap and map camera motion all gated by Reduce Motion |
| REQ-UX-034 | 01-ux.md | `App/ScreensLibrary.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — every panel uses the opaque palette surface |
| REQ-UX-035 | 01-ux.md | `Packages/CockpitDesign/Sources/CockpitDesign/Theme.swift`, `App/ScreensLibrary.swift` | `CockpitDesignTests` contrast suite | partial: non-colour cues and contrast maths present; Bold Text not wired |
| REQ-UX-036 | 01-ux.md | `App` | `Tests/JetBatuTests/SnapshotMatrixTests.swift` → `g8-snapshots.json` | verified: 54 rendered snapshots over 4 pinned layouts at baseline and AX3 |
| REQ-UX-040 | 01-ux.md | `App/ScreensLibrary.swift` | `unsigned iOS + macOS build (run 51327790455)` | partial: logbook and charts have empty states; an empty search falls back to featured hubs |
| REQ-UX-041 | 01-ux.md | `App/AppEnvironment.swift` | `unsigned iOS + macOS build (run 51327790455)` | partial: store-status banner only; quota and offline states are not distinguished |
| REQ-UX-042 | 01-ux.md | `App/ArrivalAlerts.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — denial leaves the timer intact and explains once |
| REQ-UX-043 | 01-ux.md | `App/AppEnvironment.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | partial: `openSession()` restore unit-tested; relaunch never exercised |
| REQ-UX-044 | 01-ux.md | `Packages/AviationCore/Sources/AviationCore/FlightTimerEngine.swift` | `Packages/AviationCore/Tests/AviationCoreTests` | partial: `reconcile()` verified in the engine; the cockpit does not call it yet |
| REQ-CORE-001 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/GeoCoordinate.swift` | `Packages/AviationCore/Tests/AviationCoreTests/GeodesyTests.swift` | verified |
| REQ-CORE-002 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/Geodesy.swift` | `Packages/AviationCore/Tests/AviationCoreTests/GeodesyTests.swift` | verified |
| REQ-CORE-003 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/Geodesy.swift` | `Packages/AviationCore/Tests/AviationCoreTests/GeodesyTests.swift` | verified |
| REQ-CORE-004 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/Geodesy.swift` | `Packages/AviationCore/Tests/AviationCoreTests/GeodesyTests.swift` | verified |
| REQ-CORE-005 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/GeoCoordinate.swift` | `Scripts/audit_legacy_apis.sh` | verified |
| REQ-CORE-010 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightDuration.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightDurationTests.swift` | verified |
| REQ-CORE-011 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightDuration.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightDurationTests.swift` | verified |
| REQ-CORE-012 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightDuration.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightDurationTests.swift` | verified |
| REQ-CORE-013 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightDuration.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightDurationTests.swift` | verified |
| REQ-CORE-014 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightDuration.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightDurationTests.swift` | verified |
| REQ-CORE-015 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightDuration.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightDurationTests.swift` | verified |
| REQ-CORE-020 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/AirportStore.swift` | `Packages/AviationCore/Tests/AviationCoreTests/DestinationSuggestionTests.swift` | verified |
| REQ-CORE-021 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/AirportStore.swift` | `Packages/AviationCore/Tests/AviationCoreTests/DestinationSuggestionTests.swift` | verified |
| REQ-CORE-022 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/AirportStore.swift` | `Packages/AviationCore/Tests/AviationCoreTests/DestinationSuggestionTests.swift` | verified |
| REQ-CORE-023 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/AirportStore.swift` | `Packages/AviationCore/Tests/AviationCoreTests/DestinationSuggestionTests.swift` | verified |
| REQ-CORE-024 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/TextFolding.swift` | `Packages/AviationCore/Tests/AviationCoreTests/AirportSearchTests.swift` | verified |
| REQ-CORE-025 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/AirportStore.swift` | `Packages/AviationCore/Tests/AviationCoreTests/AirportSearchTests.swift` | verified (release-mode benchmark) |
| REQ-CORE-030 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/GreatCircleRoute.swift` | `Packages/AviationCore/Tests/AviationCoreTests/GreatCircleRouteTests.swift` | verified |
| REQ-CORE-031 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/GreatCircleRoute.swift` | `Packages/AviationCore/Tests/AviationCoreTests/GreatCircleRouteTests.swift` | verified |
| REQ-CORE-032 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/GreatCircleRoute.swift` | `Packages/AviationCore/Tests/AviationCoreTests/GreatCircleRouteTests.swift` | verified |
| REQ-CORE-033 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/GreatCircleRoute.swift` | `Packages/AviationCore/Tests/AviationCoreTests/GreatCircleRouteTests.swift` | verified |
| REQ-CORE-040 | 02-core-physics.md | `Scripts/build_airports_json.py` | `Scripts/build_airports_json.py --self-test` | verified |
| REQ-CORE-041 | 02-core-physics.md | `Scripts/validate_airports.py` | `Packages/AviationCore/Tests/AviationCoreTests/AirportDatasetTests.swift` | verified |
| REQ-CORE-042 | 02-core-physics.md | `Scripts/validate_airports.py` | `Packages/AviationCore/Tests/AviationCoreTests/AirportDatasetTests.swift` | verified |
| REQ-CORE-043 | 02-core-physics.md | `Scripts/hub_ranks.json` | `Packages/AviationCore/Tests/AviationCoreTests/AirportDatasetTests.swift` | verified |
| REQ-CORE-044 | 02-core-physics.md | `Scripts/build_country_catalog.py` | `Packages/AviationCore/Tests/AviationCoreTests/AirportDatasetTests.swift` | verified |
| REQ-CORE-045 | 02-core-physics.md | `Scripts/airports.sha256` | `Scripts/validate_airports.py --self-test` | verified |
| REQ-CORE-050 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightTimerEngine.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightTimerEngineTests.swift` | verified |
| REQ-CORE-051 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightTimerEngine.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightTimerEngineTests.swift` | verified |
| REQ-CORE-052 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightTimerEngine.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightTimerEngineTests.swift` | verified |
| REQ-CORE-053 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightTimerEngine.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightTimerEngineTests.swift` | verified |
| REQ-CORE-054 | 02-core-physics.md | `Packages/AviationCore/Sources/AviationCore/FlightTimerEngine.swift` | `Packages/AviationCore/Tests/AviationCoreTests/FlightTimerEngineTests.swift` | verified |
| REQ-DATA-001 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/ManagedObjectModelFactory.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/ManagedObjectModelTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-002 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/ManagedObjectModelFactory.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/ManagedObjectModelTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-003 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/PersistenceSchema.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/ManagedObjectModelTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-004 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/ManagedObjectModelFactory.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/ManagedObjectModelTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-005 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/ManagedObjectModelFactory.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/ManagedObjectModelTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-006 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/PersistenceSchema.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/ManagedObjectModelTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-007 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/CloudKitSchema.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/SchemaParityTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-010 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/PersistenceStack.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-011 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/PersistenceStack.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-012 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/PersistenceStack.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift + HistoryAndMigrationTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-013 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-020 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-021 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/PersistenceStack.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/HistoryAndMigrationTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-022 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/ManagedObjectModelFactory.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/HistoryAndMigrationTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-023 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/ExportAndWipeTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-024 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/ExportAndWipeTests.swift` | verified (macOS CI, 47 tests) |
| REQ-DATA-030 | 03-persistence.md | `App/AppEnvironment.swift` | `unsigned iOS + macOS build (run 51327790455)` | built — the slice uses `FlightLog` only, no in-memory fake in the shipping path |
| REQ-DATA-031 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified: retry path unit-tested |
| REQ-DATA-032 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified (macOS CI, 47 tests) (openSession restore) |
| REQ-PLAT-001 | 04-platforms.md | `Packages/AviationCore` | `Build iOS/macOS/watchOS/widgets/watch widgets (run 51336090829)` | built — consumed by all five targets |
| REQ-PLAT-002 | 04-platforms.md | `Packages/SharedFlightState/Sources/SharedFlightState/ActiveFlightAppGroupStore.swift` | `Packages/SharedFlightState/Tests/SharedFlightStateTests` | verified: probe-and-fallback store unit-tested; macOS team-prefix group needs signing |
| REQ-PLAT-003 | 04-platforms.md | `App/PhoneWatchSync.swift`, `Watch/WatchSyncManager.swift` | `Build iOS + macOS + watchOS (run 51336090829)` | partial: snapshot, counts and home base mirrored; profile/theme mirroring not sent yet |
| REQ-PLAT-010 | 04-platforms.md | `App`, `Widgets`, `Watch` | `Scripts/audit_legacy_apis.sh --self-test` | built — deployment targets pinned to 16.0/13.0/9.0, newer APIs guarded |
| REQ-PLAT-011 | 04-platforms.md | `App/Info.plist` | `Scripts/audit_gates.py --gate G10` | verified statically: `UIBackgroundModes` contains audio |
| REQ-PLAT-012 | 04-platforms.md | `App/RootView.swift` | `Build iPad family (run 51336090829)` | partial: universal layout compiles for iPad; Split View never exercised |
| REQ-PLAT-013 | 04-platforms.md | `App/ScreensCockpit.swift` | `Build iOS (run 51336090829)` | built — explainer, 15/20/30 s grace and OLED keep-awake shipped; runtime diversion not observed |
| REQ-PLAT-020 | 04-platforms.md | `App/MacRootView.swift` | `Build macOS (run 51336090829)` | built — `NavigationSplitView` shell with sidebar |
| REQ-PLAT-021 | 04-platforms.md | `App`, `Packages/AudioHaptics` | `Scripts/audit_legacy_apis.sh` | verified statically by the guard audit |
| REQ-PLAT-022 | 04-platforms.md | `App/MacMenuBar.swift` | `Build macOS (run 51336090829)` | built — MenuBarExtra start/pause/resume/land plus a live countdown; never clicked |
| REQ-PLAT-030 | 04-platforms.md | `Watch/JetBatuWatchApp.swift`, `Watch/Info.plist` | `Build JetBatuWatch (run 51336090829)` | built — single target, `WKApplication`, no WatchKit extension |
| REQ-PLAT-031 | 04-platforms.md | `WatchWidgets/JetBatuWatchWidgetsBundle.swift` | `Build JetBatuWatchWidgets (run 51336090829)` | built — separate WidgetKit extension |
| REQ-PLAT-032 | 04-platforms.md | `Watch/WatchFlightModel.swift` | `Build JetBatuWatch (run 51336090829)` | partial: watch starts/pauses/lands against the shared store and reports counts; phone-side reconciliation is one-way |
| REQ-PLAT-040 | 04-platforms.md | `Widgets/` | `Build JetBatuWidgets (run 51336090829)` | built — Live Activity plus Home/Lock widgets |
| REQ-PLAT-041 | 04-platforms.md | `Widgets/FlightLiveActivityWidget.swift`, `App/FlightActivityController.swift` | `Scripts/audit_legacy_apis.sh` | verified: guarded by `#if os(iOS)` and nested 16.1/16.2 availability, enforced by the audit |
| REQ-PLAT-042 | 04-platforms.md | `Widgets/FlightIntents.swift`, `Widgets/FlightSummaryWidget.swift` | `Scripts/audit_legacy_apis.sh --self-test`, `ContentCoverageTests` | built — iOS 17 intents behind `@available`, `widgetURL` on every widget |
| REQ-PLAT-043 | 04-platforms.md | `Widgets/FlightWidgetProvider.swift` | `Build JetBatuWidgets (run 51336090829)` | built — native timer/progress text, no widget-side ticking |
| REQ-PLAT-044 | 04-platforms.md | `Packages/SharedFlightState/Sources/SharedFlightState/ActiveFlightSnapshot.swift` | `SharedFlightStateTests` (8-hour cap suite) | verified: cap and refresh date unit-tested; banner rendering unobserved |
| REQ-PLAT-050 | 04-platforms.md | `Packages/AudioHaptics/Sources/AudioHaptics/ProceduralSynth.swift` | `Packages/AudioHaptics/Tests/AudioHapticsTests` | verified: four channels asserted by name and level |
| REQ-PLAT-051 | 04-platforms.md | `Packages/AudioHaptics/Sources/AudioHaptics/AudioMixer.swift` | `Scripts/audit_gates.py --gate G10` | verified statically: `AVAudioEngine` + `AVAudioSourceNode`, no bundled assets |
| REQ-PLAT-052 | 04-platforms.md | `Packages/AudioHaptics/Sources/AudioHaptics/AudioMixer.swift` | `Packages/AudioHaptics/Tests` | verified statically: `.playback`/`.mixWithOthers` under `#if os(iOS)`; macOS build excludes `AVAudioSession` |
| REQ-PLAT-053 | 04-platforms.md | `Packages/AudioHaptics/Sources/AudioHaptics/AudioMixer.swift` | `Packages/AudioHaptics/Tests` | verified statically: no-op fallback path; haptics never fired |
| REQ-PLAT-060 | 04-platforms.md | `Scripts/generate_app_icons.py` | `Scripts/generate_app_icons.py --self-test` | verified |
| REQ-PLAT-061 | 04-platforms.md | `App/Assets.xcassets`, `Watch/Assets.xcassets` | `Scripts/audit_gates.py --gate G9`, `generate_app_icons.py --self-test` | verified: iOS 13-file, macOS 10-file and watchOS single-size icon sets plus 3 alternate sets |
| REQ-PLAT-062 | 04-platforms.md | `Scripts/generate_app_icons.py` | `Scripts/generate_app_icons.py --self-test` | verified |
| REQ-LEGAL-001 | 05-legal.md | `App/ScreensLibrary.swift`, `Docs/legal/privacy.html` | `Scripts/audit_gates.py --gate G12`, `ContentCoverageTests` | built — in-app screen renders the shipped page; counsel review still required |
| REQ-LEGAL-002 | 05-legal.md | `App/ScreensLibrary.swift`, `Docs/legal/terms.html` | `Scripts/audit_gates.py --gate G12`, `ContentCoverageTests` | built — screen plus inline aviation-safety disclaimer |
| REQ-LEGAL-003 | 05-legal.md | `App/ScreensLibrary.swift`, `Docs/legal/data-transparency.html` | `Scripts/audit_gates.py --gate G12`, `ContentCoverageTests` | built — counts, JSON/CSV export and double-confirmed delete |
| REQ-LEGAL-004 | 05-legal.md | `App/ScreensLibrary.swift`, `Docs/legal/licenses.html` | `Scripts/audit_gates.py --gate G12`, `ContentCoverageTests` | built — OurAirports and Apple attribution |
| REQ-LEGAL-005 | 05-legal.md | `App/ScreensLibrary.swift`, `Docs/legal/about.html` | `Scripts/audit_gates.py --gate G12`, `ContentCoverageTests` | built — version/build shown, diagnostics copy opt-in |
| REQ-LEGAL-006 | 05-legal.md | `App/ScreensLibrary.swift` | `Scripts/audit_gates.py --gate G12` | built — the disclaimer renders on every legal screen, not only in HTML |
| REQ-LEGAL-010 | 05-legal.md | `App/PrivacyInfo.xcprivacy` | `Scripts/audit_gates.py --gate G12` | verified (manifests present) |
| REQ-LEGAL-011 | 05-legal.md | `App/PrivacyInfo.xcprivacy` | `Scripts/audit_gates.py --gate G12` | verified (manifests present) |
| REQ-LEGAL-012 | 05-legal.md | `Widgets/PrivacyInfo.xcprivacy` | `Scripts/audit_gates.py --gate G12` | verified (manifests present) |
| REQ-LEGAL-013 | 05-legal.md | `Watch/PrivacyInfo.xcprivacy` | `Scripts/audit_legacy_apis.sh` | verified |
| REQ-LEGAL-014 | 05-legal.md | `WatchWidgets/PrivacyInfo.xcprivacy` | `Scripts/audit_gates.py --gate G12` | verified (manifests present) |
| REQ-LEGAL-015 | 05-legal.md | `App/Info.plist` | `Scripts/audit_gates.py --gate G12` | verified (plist key present) |
| REQ-LEGAL-020 | 05-legal.md | `App/Resources/Localizable.xcstrings` | `ContentCoverageTests.testCatalogIsSingleEnglishLocaleWithNamespaceKeys` | verified: single `en` locale, 166 keys |
| REQ-LEGAL-021 | 05-legal.md | `App/L10n.swift` | `ContentCoverageTests.testScreensReferenceOnlyDeclaredConstants` | partial: every screen constant resolves through `L10n`; the scan covers constants, not raw literals |
| REQ-LEGAL-030 | 05-legal.md | `Docs/appstore/` | `Scripts/audit_gates.py --gate G16` | verified: metadata, keywords, nutrition label, review notes and TestFlight runbook content-validated |
| REQ-LEGAL-031 | 05-legal.md | `ExportOptions.plist` | `Scripts/audit_gates.py --gate G16` | verified: parsed with plistlib, `app-store` method plus four bundle IDs |
| REQ-LEGAL-032 | 05-legal.md | `ci_scripts/ci_post_clone.sh` | `Scripts/audit_gates.py --gate G16` | verified (hook present) |
| REQ-LEGAL-040 | 05-legal.md | `Scripts/audit_gates.py` | `Scripts/audit_gates.py --gate G0` | verified (secret scan) |

## M5 and M6 evidence map

| Artefact | Produced by | Gate |
| --- | --- | --- |
| `g8-snapshots/*.png` (54 files) | `JetBatuTests.SnapshotMatrixTests.testPinnedLayoutMatrix` | G8 |
| `g8-snapshots.json` | same test | G8 |
| `g8-viewthatfits.json` | `SnapshotMatrixTests.testViewThatFitsCandidatesResolveAtEveryPinnedWidth` | G8 |
| `g8-macos-layout.json` | `JetBatuMacTests.MacLayoutTests` (3 tests) | G8, G7 |
| `g7-accessibility.json` (59 checks) | `JetBatuTests.AccessibilityProfileTests` (6 tests) | G7 |
| `g13-perf.json` | `JetBatuTests.PerformanceBudgetTests` (3 tests) | G13 |
| `g13-search-performance.log` (release p95) | `AviationCoreTests.AirportSearchTests.testSearchPerformanceBudget` | G13 |
| `g14-failure-matrix.json` (31 cases) | `JetBatuTests.FailureMatrixTests` (7 tests) | G14 |
| `gates-report.json` (G0–G16) | `python3 Scripts/audit_gates.py` in the macOS job | all |
| `Docs/appstore/*.md`, `ExportOptions.plist` | hand-written release kit | G16 |
| `g1-embedding.log` | CI step after the iOS build (`JetBatu.app/PlugIns`, `JetBatu.app/Watch`) | G1, embedding |

## Gate Ownership by Milestone

| Milestone | Gates owned |
| --- | --- |
| M0 | G0, G2 |
| M1 | G3 |
| M2 | G4 |
| M3 | G5, G6, G9, G11, G12 |
| M4 | G1, G10 |
| M5 | G7, G8, G13, G14, G15 |
| M6 | G16 |

`Scripts/audit_gates.py --scope M0` runs only the gates a milestone owns.
