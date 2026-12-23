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
| REQ-UX-001 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-002 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-003 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-004 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-005 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-006 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-007 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-010 | 01-ux.md | `App/RootView.swift` | `unsigned iOS build on macOS CI` | partial: loop implemented, M3 completes the UI |
| REQ-UX-011 | 01-ux.md | `App/PlannerViews.swift` | `unsigned iOS build on macOS CI` | partial: tear gesture + single-board guard |
| REQ-UX-012 | 01-ux.md | `App/CockpitViews.swift` | `unsigned iOS build on macOS CI` | partial: explicit Land action |
| REQ-UX-013 | 01-ux.md | `App/AppEnvironment.swift` | `unsigned iOS build on macOS CI` | partial: failure message keeps the session |
| REQ-UX-014 | 01-ux.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified: newest-first query |
| REQ-UX-020 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-021 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-022 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-023 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-024 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-030 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-031 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-032 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-033 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-034 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-035 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-036 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-040 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-041 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-042 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-043 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-UX-044 | 01-ux.md | `App` | `pending M3 test target` | planned — M3 |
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
| REQ-DATA-030 | 03-persistence.md | `App/AppEnvironment.swift` | `unsigned iOS build on macOS CI` | partial: slice wired to real persistence; UI run pending |
| REQ-DATA-031 | 03-persistence.md | `App/AppEnvironment.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | partial: retry path present, UI run pending |
| REQ-DATA-032 | 03-persistence.md | `Packages/CloudPersistence/Sources/CloudPersistence/FlightLog.swift` | `Packages/CloudPersistence/Tests/CloudPersistenceTests/StoreTests.swift` | verified (macOS CI, 47 tests) (openSession restore) |
| REQ-PLAT-001 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-002 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-003 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-010 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-011 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-012 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-013 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-020 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-021 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-022 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-030 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-031 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-032 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-040 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-041 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-042 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-043 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-044 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-050 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-051 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-052 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-053 | 04-platforms.md | `App` | `pending M4 test target` | planned — M4 |
| REQ-PLAT-060 | 04-platforms.md | `Scripts/generate_app_icons.py` | `Scripts/generate_app_icons.py --self-test` | verified |
| REQ-PLAT-061 | 04-platforms.md | `App/Assets.xcassets` | `Scripts/audit_gates.py --gate G9` | partial: icon sets shipped, personalization at M3 |
| REQ-PLAT-062 | 04-platforms.md | `Scripts/generate_app_icons.py` | `Scripts/generate_app_icons.py --self-test` | verified |
| REQ-LEGAL-001 | 05-legal.md | `Docs/legal/privacy.html` | `Scripts/audit_gates.py --gate G12` | partial: HTML shipped, in-app screen at M3 |
| REQ-LEGAL-002 | 05-legal.md | `Docs/legal/terms.html` | `Scripts/audit_gates.py --gate G12` | partial: HTML shipped, in-app screen at M3 |
| REQ-LEGAL-003 | 05-legal.md | `Docs/legal/data-transparency.html` | `Scripts/audit_gates.py --gate G12` | partial: HTML shipped, in-app screen at M3 |
| REQ-LEGAL-004 | 05-legal.md | `Docs/legal/licenses.html` | `Scripts/audit_gates.py --gate G12` | partial: HTML shipped, in-app screen at M3 |
| REQ-LEGAL-005 | 05-legal.md | `Docs/legal/about.html` | `Scripts/audit_gates.py --gate G12` | partial: HTML shipped, in-app screen at M3 |
| REQ-LEGAL-006 | 05-legal.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-LEGAL-010 | 05-legal.md | `App/PrivacyInfo.xcprivacy` | `Scripts/audit_gates.py --gate G12` | verified (manifests present) |
| REQ-LEGAL-011 | 05-legal.md | `App/PrivacyInfo.xcprivacy` | `Scripts/audit_gates.py --gate G12` | verified (manifests present) |
| REQ-LEGAL-012 | 05-legal.md | `Widgets/PrivacyInfo.xcprivacy` | `Scripts/audit_gates.py --gate G12` | verified (manifests present) |
| REQ-LEGAL-013 | 05-legal.md | `Watch/PrivacyInfo.xcprivacy` | `Scripts/audit_legacy_apis.sh` | verified |
| REQ-LEGAL-014 | 05-legal.md | `WatchWidgets/PrivacyInfo.xcprivacy` | `Scripts/audit_gates.py --gate G12` | verified (manifests present) |
| REQ-LEGAL-015 | 05-legal.md | `App/Info.plist` | `Scripts/audit_gates.py --gate G12` | verified (plist key present) |
| REQ-LEGAL-020 | 05-legal.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-LEGAL-021 | 05-legal.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-LEGAL-030 | 05-legal.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-LEGAL-031 | 05-legal.md | `App` | `pending M3 test target` | planned — M3 |
| REQ-LEGAL-032 | 05-legal.md | `ci_scripts/ci_post_clone.sh` | `Scripts/audit_gates.py --gate G16` | verified (hook present) |
| REQ-LEGAL-040 | 05-legal.md | `Scripts/audit_gates.py` | `Scripts/audit_gates.py --gate G0` | verified (secret scan) |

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
