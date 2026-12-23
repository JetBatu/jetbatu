# SPEC 03 — CloudPersistence (Core Data + CloudKit Private + Local-Only)

## Model

| ID | Requirement |
| --- | --- |
| REQ-DATA-001 | The `NSManagedObjectModel` is built programmatically in code; there is no `.xcdatamodeld` resource. |
| REQ-DATA-002 | `versionIdentifiers == ["1.0.0"]` and lightweight migration options are enabled. |
| REQ-DATA-003 | Entities in v1.0: `CDPilotProfile`, `CDStudySubject`, `CDFlightSession`, `CDPassportStamp`. |
| REQ-DATA-004 | Every attribute is optional or default-valued; every relationship is optional with an inverse; there are zero uniqueness constraints and zero ordered relationships. |
| REQ-DATA-005 | Ordering uses an explicit `Int32 sortIndex`, never `NSOrderedSet`. |
| REQ-DATA-006 | Sessions store only `originIATA` and `destinationIATA` strings; airport records are not denormalized into the store. |
| REQ-DATA-007 | An automated parity test proves the programmatic model matches `CloudKit/schema.ckdb` 1:1 (entities, attributes, types, relationships). |

## Store Modes

| ID | Requirement |
| --- | --- |
| REQ-DATA-010 | The stack detects whether CloudKit entitlements are active and, when absent, falls back to a local-only container without crashing. |
| REQ-DATA-011 | `JETBATU_LOCAL_ONLY=1` forces the local-only path. |
| REQ-DATA-012 | The CloudKit configuration uses the private database of `iCloud.com.jetbatu.app` with `NSPersistentHistoryTrackingKey` and remote-change notification enabled. |
| REQ-DATA-013 | `NSManagedObject` never escapes `context.perform`; callers receive `Sendable` DTOs. |

## Tests

| ID | Requirement |
| --- | --- |
| REQ-DATA-020 | Fast unit tests run on `NSInMemoryStoreType`. |
| REQ-DATA-021 | `CloudPersistenceTests` also runs temporary-file SQLite tests, because persistent history genuinely requires SQLite. |
| REQ-DATA-022 | A lightweight-migration test loads the v1.0.0 model against a store created with a reduced attribute set and asserts successful open. |
| REQ-DATA-023 | Export produces both JSON and CSV covering profile, subjects, sessions, and stamps. |
| REQ-DATA-024 | Delete-all removes every object locally and, when CloudKit is active, issues the corresponding CloudKit deletions. |

## Vertical Slice

| ID | Requirement |
| --- | --- |
| REQ-DATA-030 | Plan → Board → Fly → Land → Stamp → Logbook completes against real persistence with no in-memory fake in the shipping path. |
| REQ-DATA-031 | A partially failed stamp save leaves the session intact and retryable. |
| REQ-DATA-032 | Relaunching after a mid-flight kill restores the running session. |
