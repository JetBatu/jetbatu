# SPEC 02 — AviationCore Physics, Dataset & Timer

`Packages/AviationCore` is pure Swift + Foundation. It must compile and pass `swift test` on Linux.

## Geometry

| ID | Requirement |
| --- | --- |
| REQ-CORE-001 | `GeoCoordinate` is `latitude: Double, longitude: Double`, conforming to `Codable, Hashable, Sendable`. |
| REQ-CORE-002 | Great-circle distance uses the Vincenty inverse formula on the WGS-84 ellipsoid (a = 6378137.0 m, f = 1/298.257223563) and returns kilometres. |
| REQ-CORE-003 | Near-antipodal or non-converging Vincenty iterations fall back to the Haversine formula; the fallback is explicit in the result, never silent. |
| REQ-CORE-004 | Distance is symmetric: `distance(a, b) == distance(b, a)` within 1e-9 km. |
| REQ-CORE-005 | `Coordinate` bridging to `CLLocationCoordinate2D` happens only in `CockpitDesign`, never in `AviationCore`. |

## Duration Pipeline (exact order, no reordering)

| ID | Requirement |
| --- | --- |
| REQ-CORE-010 | Step 1: `d = vincentyKm * 1.04` (airway routing factor). |
| REQ-CORE-011 | Step 2: `T_raw = 20 + (min(d, 300) / 550) * 60 + (max(0, d - 300) / 840) * 60` minutes. |
| REQ-CORE-012 | Step 3: `baseRounded = Int((T_raw / 5.0).rounded()) * 5`. |
| REQ-CORE-013 | Step 4: Standard keeps `baseRounded`; Supersonic computes `Int(((Double(baseRounded) * 0.5) / 5.0).rounded()) * 5`. Supersonic halves the planned focus duration only, never the clock tick rate. |
| REQ-CORE-014 | Step 5: clamp to `>= 25` minutes Standard and `>= 15` minutes Supersonic. |
| REQ-CORE-015 | The pipeline is a single function returning a structured result with `greatCircleKm`, `routedKm`, `rawMinutes`, `baseRoundedMinutes`, `finalMinutes`, and `speedMode`, so tests assert each stage. |

## Destination Suggestion

| ID | Requirement |
| --- | --- |
| REQ-CORE-020 | Suggestion starts with `tolerance = 10` minutes around `targetMinutes`. |
| REQ-CORE-021 | If fewer than 6 airports match, tolerance expands by +5 minutes up to ±60 minutes (inclusive). |
| REQ-CORE-022 | If ±60 minutes still yields fewer than 6, return the 6 nearest airports by great-circle distance with their real durations and set `isFallbackNearest = true`; the UI labels them "Nearest Available Routes". |
| REQ-CORE-023 | Suggestions exclude the origin airport and results are deterministically ordered. |
| REQ-CORE-024 | Search matches IATA, ICAO, city, and airport name, and is diacritic- and case-insensitive (`Zurich` finds `Zürich`). |
| REQ-CORE-025 | Search p95 latency is under 1 ms over the full dataset (G13). |

## Great-Circle Route

| ID | Requirement |
| --- | --- |
| REQ-CORE-030 | `GreatCircleRoute` interpolates 120 steps of spherical linear interpolation. |
| REQ-CORE-031 | The route exposes `coordinate(at:)` and `bearing(at:)`. |
| REQ-CORE-032 | Altitude follows a 3-phase curve: climb, cruise (feet only), descent. |
| REQ-CORE-033 | Routes crossing the ±180° antimeridian split into multiple segments; verified on `HND → LAX` and `SYD → SCL`. |

## Dataset

| ID | Requirement |
| --- | --- |
| REQ-CORE-040 | `airports.json` is generated from OurAirports by `Scripts/build_airports_json.py`; hand-typing coordinates is forbidden. |
| REQ-CORE-041 | The dataset holds at least 650 unique valid IATA codes with zero duplicates and valid lat/lon ranges. |
| REQ-CORE-042 | Regional minimums: AF ≥ 90, AS ≥ 120, EU ≥ 140, NA ≥ 115, SA ≥ 70, OC ≥ 50. |
| REQ-CORE-043 | Expedition outposts must be present: LYR, USH, GOH, IPC, GPS, PBH, ZQN, PPT, NAN, MRU, SEZ, SID, ANC, HNL. |
| REQ-CORE-044 | `region` decodes into the closed `AirportRegion` enum; `continent` derives from `countryCode` at runtime; `countryName` and `flagEmoji` derive at runtime. |
| REQ-CORE-045 | A SHA-256 checksum of `airports.json` is stored in `Scripts/airports.sha256` and validated by `Scripts/validate_airports.py`. |

## Timer

| ID | Requirement |
| --- | --- |
| REQ-CORE-050 | `FlightTimerEngine` uses `ContinuousClock` exclusively; `systemUptime` is banned. |
| REQ-CORE-051 | State is `idle`, `running(remaining:)`, `paused(remaining:)`, `landed` with remaining time derived from a monotonic start instant. |
| REQ-CORE-052 | Pause and resume preserve remaining time to within 50 ms of injected clock advancement. |
| REQ-CORE-053 | The engine reconciles against a persisted `targetEndDate` after relaunch or a significant clock change (reboot fallback). |
| REQ-CORE-054 | Timer drift stays under 1 s over a simulated multi-hour run (G13). |
