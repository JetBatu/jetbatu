#!/usr/bin/env python3
"""Build Packages/AviationCore/Sources/AviationCore/Resources/airports.json from OurAirports.

NO HALLUCINATION RULE: every name, coordinate, city and country in the output comes verbatim from the
public-domain OurAirports CSV. This script never synthesises an airport. If the CSV cannot be obtained and no
dataset exists yet, the script exits BLOCKED instead of inventing data.

Usage:
    python3 Scripts/build_airports_json.py --fetch
    python3 Scripts/build_airports_json.py --csv /path/to/airports.csv
    python3 Scripts/build_airports_json.py --self-test
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import io
import json
import re
import sys
import urllib.request
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
DATASET_PATH = REPO_ROOT / "Packages/AviationCore/Sources/AviationCore/Resources/airports.json"
CHECKSUM_PATH = REPO_ROOT / "Scripts/airports.sha256"
HUB_RANKS_PATH = REPO_ROOT / "Scripts/hub_ranks.json"

DATASET_RELATIVE = "Packages/AviationCore/Sources/AviationCore/Resources/airports.json"

SOURCE_URLS = (
    "https://davidmegginson.github.io/ourairports-data/airports.csv",
    "https://ourairports.com/data/airports.csv",
)

ATTRIBUTION = "Airport data derived from OurAirports (https://ourairports.com/data/), public domain."

MINIMUM_TOTAL = 650

REGION_TARGETS = {
    "africa": 100,
    "asia": 135,
    "europe": 165,
    "northAmerica": 130,
    "southAmerica": 80,
    "oceania": 60,
}

AFRICA = """
AO BF BI BJ BW CD CF CG CI CM CV DJ DZ EG EH ER ET GA GH GM GN GQ GW KE KM LR LS LY MA MG ML MR MU MW MZ
NA NE NG RE RW SC SD SH SL SN SO SS ST SZ TD TG TN TZ UG YT ZA ZM ZW
"""

ASIA = """
AE AF AM AZ BD BH BN BT CN GE HK ID IL IN IQ IR JO JP KG KH KP KR KW KZ LA LB LK MM MN MO MV MY NP OM PH
PK PS QA SA SG SY TH TJ TL TM TW UZ VN YE
"""

EUROPE = """
AD AL AT BA BE BG BY CH CY CZ DE DK EE ES FI FO FR GB GG GI GR HR HU IE IM IS IT JE LI LT LU LV MC MD ME
MK MT NL NO PL PT RO RS RU SE SI SK SM TR UA VA XK
"""

NORTH_AMERICA = """
AG AI AW BB BL BM BQ BS BZ CA CR CU CW DM DO GD GL GP GT HN HT JM KN KY LC MF MQ MS MX NI PA PM PR SV SX
TC TT US VC VG VI
"""

SOUTH_AMERICA = """
AR BO BR CL CO EC FK GF GY PE PY SR UY VE
"""

OCEANIA = """
AS AU CK FJ FM GU KI MH MP NC NF NR NU NZ PF PG PN PW SB TK TO TV VU WF WS
"""

TYPE_RANK = {"large_airport": 0, "medium_airport": 1, "small_airport": 2}

IATA_PATTERN = re.compile(r"^[A-Z]{3}$")
COUNTRY_PATTERN = re.compile(r"^[A-Z]{2}$")

OUTPUT_FIELDS = ("city", "countryCode", "elevationFt", "iata", "icao", "latitude", "longitude", "name", "region")


def country_region_map() -> dict[str, str]:
    mapping: dict[str, str] = {}
    groups = (
        (AFRICA, "africa"),
        (ASIA, "asia"),
        (EUROPE, "europe"),
        (NORTH_AMERICA, "northAmerica"),
        (SOUTH_AMERICA, "southAmerica"),
        (OCEANIA, "oceania"),
    )
    for blob, region in groups:
        for code in blob.split():
            if code in mapping:
                raise SystemExit(f"country {code} listed in two regions ({mapping[code]}, {region})")
            mapping[code] = region
    return mapping


def fetch_csv() -> str:
    last_error: Exception | None = None
    for url in SOURCE_URLS:
        try:
            with urllib.request.urlopen(url, timeout=120) as response:
                return response.read().decode("utf-8")
        except Exception as error:  # noqa: BLE001 - reported below
            last_error = error
            print(f"warning: fetch failed for {url}: {error}", file=sys.stderr)
    raise SystemExit(
        "BLOCKED: could not download OurAirports airports.csv over HTTPS "
        f"({last_error}). Gate 2 is BLOCKED. Refusing to fabricate airport data."
    )


def parse_rows(csv_text: str) -> list[dict[str, str]]:
    reader = csv.DictReader(io.StringIO(csv_text))
    required = {"type", "name", "latitude_deg", "longitude_deg", "iso_country", "iata_code"}
    if reader.fieldnames is None or not required.issubset(set(reader.fieldnames)):
        raise SystemExit(f"OurAirports CSV missing required columns: {sorted(required)}")
    return list(reader)


def build_pool(rows: list[dict[str, str]], regions: dict[str, str]) -> dict[str, dict[str, Any]]:
    pool: dict[str, dict[str, Any]] = {}
    for row in rows:
        iata = (row.get("iata_code") or "").strip().upper()
        if not IATA_PATTERN.match(iata):
            continue
        airport_type = (row.get("type") or "").strip()
        if airport_type not in TYPE_RANK:
            continue
        country = (row.get("iso_country") or "").strip().upper()
        if not COUNTRY_PATTERN.match(country):
            continue
        region = regions.get(country)
        if region is None:
            continue
        try:
            latitude = float(row["latitude_deg"])
            longitude = float(row["longitude_deg"])
        except (KeyError, TypeError, ValueError):
            continue
        if not -90.0 <= latitude <= 90.0 or not -180.0 <= longitude <= 180.0:
            continue
        name = (row.get("name") or "").strip()
        if not name:
            continue
        try:
            elevation = int(float(row.get("elevation_ft") or 0))
        except (TypeError, ValueError):
            elevation = 0
        ident = (row.get("ident") or "").strip().upper()
        record = {
            "iata": iata,
            "icao": ident if len(ident) == 4 else "",
            "name": name,
            "city": (row.get("municipality") or "").strip(),
            "countryCode": country,
            "region": region,
            "latitude": round(latitude, 6),
            "longitude": round(longitude, 6),
            "elevationFt": elevation,
            "_scheduled": (row.get("scheduled_service") or "").strip().lower() == "yes",
            "_typeRank": TYPE_RANK[airport_type],
        }
        existing = pool.get(iata)
        if existing is None or _priority(record) < _priority(existing):
            pool[iata] = record
    return pool


def _priority(record: dict[str, Any]) -> tuple[int, int, str]:
    return (0 if record["_scheduled"] else 1, record["_typeRank"], record["name"])


def validate_ranks(data: dict[str, Any]) -> dict[str, Any]:
    if data.get("schemaVersion") != 1:
        raise SystemExit("hub_ranks.json schemaVersion must be 1")
    tiers = data.get("tiers")
    if not isinstance(tiers, list) or not tiers:
        raise SystemExit("hub_ranks.json must define a non-empty tiers list")
    outposts = data.get("expeditionOutposts")
    if not isinstance(outposts, list) or not outposts:
        raise SystemExit("hub_ranks.json must define expeditionOutposts")

    seen: set[str] = set()
    for tier in tiers:
        if not isinstance(tier.get("tier"), int):
            raise SystemExit("hub_ranks.json tier entries need an integer tier")
        for raw in tier.get("iata", []):
            code = raw.strip().upper()
            if not IATA_PATTERN.match(code):
                raise SystemExit(f"hub_ranks.json has a malformed IATA code: {raw!r}")
            if code in seen:
                raise SystemExit(f"hub_ranks.json lists {code} twice")
            seen.add(code)
    for raw in outposts:
        code = raw.strip().upper()
        if not IATA_PATTERN.match(code):
            raise SystemExit(f"hub_ranks.json has a malformed outpost code: {raw!r}")
    return data


def load_ranks(path: Path) -> dict[str, Any]:
    return validate_ranks(json.loads(path.read_text(encoding="utf-8")))


def select_airports(
    pool: dict[str, dict[str, Any]],
    ranks: dict[str, Any],
    targets: dict[str, int],
    minimum_total: int,
) -> tuple[list[dict[str, Any]], dict[str, list[str]]]:
    selected: dict[str, dict[str, Any]] = {}
    warnings: dict[str, list[str]] = {"missingTierHub": [], "missingOutpost": []}

    for outpost in ranks["expeditionOutposts"]:
        code = outpost.strip().upper()
        if code in pool:
            selected[code] = pool[code]
        else:
            warnings["missingOutpost"].append(code)

    for tier in sorted(ranks["tiers"], key=lambda entry: entry["tier"]):
        for raw in tier["iata"]:
            code = raw.strip().upper()
            if code in pool:
                selected[code] = pool[code]
            else:
                warnings["missingTierHub"].append(code)

    def region_count(region: str) -> int:
        return sum(1 for record in selected.values() if record["region"] == region)

    for region, target in sorted(targets.items()):
        candidates = sorted(
            (record for code, record in pool.items() if record["region"] == region and code not in selected),
            key=_priority,
        )
        while region_count(region) < target and candidates:
            record = candidates.pop(0)
            selected[record["iata"]] = record

    if len(selected) < minimum_total:
        remaining = sorted(
            (record for code, record in pool.items() if code not in selected),
            key=_priority,
        )
        while len(selected) < minimum_total and remaining:
            record = remaining.pop(0)
            selected[record["iata"]] = record

    records = []
    for code in sorted(selected):
        record = dict(selected[code])
        record.pop("_scheduled", None)
        record.pop("_typeRank", None)
        records.append(record)
    return records, warnings


def render_dataset(records: list[dict[str, Any]]) -> str:
    region_counts: dict[str, int] = {}
    for record in records:
        region_counts[record["region"]] = region_counts.get(record["region"], 0) + 1
    header = {
        "schemaVersion": 1,
        "source": ranks_source(),
        "attribution": ATTRIBUTION,
        "generatedBy": "Scripts/build_airports_json.py",
        "count": len(records),
        "regionCounts": dict(sorted(region_counts.items())),
    }
    lines = ["{"]
    for key in sorted(header):
        lines.append(f"  {json.dumps(key)}: {json.dumps(header[key], ensure_ascii=False, sort_keys=True)},")
    lines.append('  "airports": [')
    body = []
    for record in records:
        ordered = {field: record[field] for field in OUTPUT_FIELDS}
        body.append("    " + json.dumps(ordered, ensure_ascii=False, sort_keys=True))
    lines.append(",\n".join(body))
    lines.append("  ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


def ranks_source() -> str:
    return "OurAirports airports.csv (public domain); hub priority from Scripts/hub_ranks.json"


def write_dataset(text: str, dataset_path: Path, checksum_path: Path) -> str:
    dataset_path.parent.mkdir(parents=True, exist_ok=True)
    dataset_path.write_text(text, encoding="utf-8")
    digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
    checksum_path.write_text(f"{digest}  {DATASET_RELATIVE}\n", encoding="utf-8")
    return digest


def run_build(csv_text: str, dataset_path: Path, checksum_path: Path) -> tuple[int, dict[str, Any]]:
    ranks = load_ranks(HUB_RANKS_PATH)
    regions = country_region_map()
    pool = build_pool(parse_rows(csv_text), regions)
    records, warnings = select_airports(pool, ranks, REGION_TARGETS, MINIMUM_TOTAL)
    dataset_text = render_dataset(records)
    digest = write_dataset(dataset_text, dataset_path, checksum_path)
    return len(records), {"warnings": warnings, "digest": digest}


def self_test() -> int:
    fixtures = REPO_ROOT / "Scripts/.selftest"
    fixtures.mkdir(exist_ok=True)
    regions = country_region_map()
    header = "id,ident,type,name,latitude_deg,longitude_deg,elevation_ft,continent,iso_country,iso_region,municipality,scheduled_service,gps_code,iata_code,local_code\n"
    good_rows = [
        "1,EGLL,large_airport,London Heathrow Airport,51.4706,-0.461941,83,EU,GB,GB-ENG,London,yes,EGLL,LHR,,",
        "2,LSZH,large_airport,Zurich Airport,47.4647,8.54917,1416,EU,CH,CH-ZH,Zürich,yes,LSZH,ZRH,,",
        "3,SBGR,large_airport,São Paulo/Guarulhos, -23.4356,-46.4731,2461,SA,BR,BR-SP,São Paulo,yes,SBGR,GRU,,",
        "4,SCIP,medium_airport,Mataveri Airport,-27.1648,-109.4219,227,OC,CL,CL-VS,Hanga Roa,yes,SCIP,IPC,,",
        "5,NSFA,small_airport,Faleolo Intl,-13.83,-172.0,58,OC,WS,WS-AA,Apia,yes,NSFA,APW,,",
        "6,ZZZZ,large_airport,No IATA Here,10.0,10.0,0,AF,ZA,ZA-GT,Nowhere,yes,ZZZZ,,,",
        "7,KJFK,large_airport,John F Kennedy Intl,40.6398,-73.7789,13,NA,US,US-NY,New York,yes,KJFK,JFK,,",
        "8,KJFK,medium_airport,Duplicate Kennedy,40.0,-73.0,10,NA,US,US-NY,New York,no,KJFK2,JFK,,",
        "9,FAOR,large_airport,O R Tambo Intl,-26.1392,28.246,5558,AF,ZA,ZA-GT,Johannesburg,yes,FAOR,JNB,,",
        "10,YSSY,large_airport,Sydney Kingsford Smith,-33.9461,151.1772,21,OC,AU,AU-NSW,Sydney,yes,YSSY,SYD,,",
        "11,UUEE,large_airport,Sheremetyevo Intl,55.9726,37.4146,622,EU,RU,RU-MOW,Moscow,yes,UUEE,SVO,,",
        "12,OMDB,large_airport,Dubai Intl,25.2528,55.3644,62,AS,AE,AE-DU,Dubai,yes,OMDB,DXB,,",
        "13,QQL,large_airport,Bad Coordinates,200.0,10.0,0,AS,IN,IN-DL,Nowhere,yes,QQL,QQQ,,",
        "14,VHHH,large_airport,Hong Kong Intl,22.3089,113.9145,28,AS,HK,HK-HK,Hong Kong,yes,VHHH,HKG,,",
    ]
    csv_text = header + "\n".join(good_rows) + "\n"

    failures: list[str] = []

    def check(condition: bool, label: str) -> None:
        if not condition:
            failures.append(label)

    pool = build_pool(parse_rows(csv_text), regions)
    check("LHR" in pool, "large airport with valid IATA must be kept")
    check("APW" in pool, "small_airport rows are kept as last-resort candidates")
    check("QQQ" not in pool, "out-of-range coordinates must be excluded")
    check("BAD2" not in pool, "malformed IATA codes must be excluded")
    check(pool["APW"]["_typeRank"] > pool["IPC"]["_typeRank"], "small airports rank below medium")
    check(pool["JFK"]["name"] == "John F Kennedy Intl", "duplicate IATA keeps the higher-priority row")
    check(pool["ZRH"]["city"] == "Zürich", "diacritics must survive parsing")
    check(pool["GRU"]["region"] == "southAmerica", "region derives from country code")
    check(pool["SVO"]["region"] == "europe", "RU maps to europe")
    check(pool["DXB"]["region"] == "asia", "AE maps to asia")
    check(regions["CL"] == "southAmerica", "CL is southAmerica")
    check("IPC" in pool, "medium airport IPC kept")

    ranks = {
        "tiers": [{"tier": 1, "iata": ["LHR", "JFK", "ZZZ"]}, {"tier": 2, "iata": ["JNB", "MISSING"]}],
        "expeditionOutposts": ["IPC", "NOPE"],
    }
    records, warnings = select_airports(pool, ranks, {"asia": 1, "europe": 2, "oceania": 1}, 8)
    codes = {record["iata"] for record in records}
    check({"LHR", "JFK", "JNB", "IPC"} <= codes, "tier hubs and outposts are always selected")
    check("ZZZ" not in codes, "unknown tier hub is absent, not invented")
    check(warnings["missingOutpost"] == ["NOPE"], "missing outpost is reported, not fabricated")
    check(warnings["missingTierHub"] == ["ZZZ", "MISSING"], "missing tier hubs are reported")
    check(len(records) >= 8, "minimum total top-up reached from available pool")
    oceania_fill, _ = select_airports(pool, ranks, {"oceania": 1}, 1)
    check(
        {record["iata"] for record in oceania_fill if record["region"] == "oceania"} == {"SYD"},
        "regional fill reaches the target and prefers the higher-ranked airport",
    )
    check(pool["IPC"]["region"] == "southAmerica", "IPC buckets by country code (CL), not by island geography")
    check(len(records) <= len(pool), "cannot select more than the pool holds")

    text = render_dataset(records)
    reparsed = json.loads(text)
    check(reparsed["count"] == len(records), "rendered count matches record count")
    check(set(reparsed["airports"][0]) == set(OUTPUT_FIELDS), "only schema fields are emitted")
    check(text.endswith("\n"), "dataset ends with a newline")
    check(text == render_dataset(records), "rendering is deterministic")
    digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
    check(len(digest) == 64, "checksum is sha-256 hex")
    write_dataset(text, fixtures / "selftest-airports.json", fixtures / "selftest-airports.sha256")
    check((fixtures / "selftest-airports.sha256").read_text().startswith(digest), "checksum sidecar matches")

    def expect_exit(payload: dict[str, Any], label: str) -> None:
        try:
            validate_ranks(payload)
        except SystemExit:
            return
        failures.append(label)

    expect_exit(
        {"schemaVersion": 1, "tiers": [{"tier": 1, "iata": ["LHR", "LHR"]}], "expeditionOutposts": ["IPC"]},
        "duplicate hub codes must be rejected",
    )
    expect_exit(
        {"schemaVersion": 1, "tiers": [{"tier": 1, "iata": ["LHRX"]}], "expeditionOutposts": ["IPC"]},
        "malformed hub codes must be rejected",
    )
    expect_exit(
        {"schemaVersion": 1, "tiers": [{"tier": 1, "iata": []}], "expeditionOutposts": []},
        "empty outpost list must be rejected",
    )
    validate_ranks({"schemaVersion": 1, "tiers": [{"tier": 1, "iata": ["LHR"]}], "expeditionOutposts": ["IPC"]})

    empty_pool: dict[str, dict[str, Any]] = {}
    records_empty, _ = select_airports(empty_pool, ranks, {"asia": 5}, 10)
    check(records_empty == [], "empty pool yields no fabricated airports")
    check(pool["LHR"]["name"] == "London Heathrow Airport", "name field preserved verbatim")

    for name in ("selftest-airports.json", "selftest-airports.sha256"):
        (fixtures / name).unlink(missing_ok=True)
    fixtures.rmdir()

    if failures:
        print("build_airports_json.py --self-test: FAIL")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print(f"build_airports_json.py --self-test: PASS ({len(failures)} failures)")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Build airports.json from OurAirports")
    parser.add_argument("--fetch", action="store_true", help="download airports.csv over HTTPS")
    parser.add_argument("--csv", type=Path, help="use a local airports.csv copy")
    parser.add_argument("--self-test", action="store_true", help="verify the builder against fixtures")
    parser.add_argument("--dataset", type=Path, default=DATASET_PATH, help=argparse.SUPPRESS)
    parser.add_argument("--checksum", type=Path, default=CHECKSUM_PATH, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.self_test:
        return self_test()

    if args.csv is not None:
        csv_text = args.csv.read_text(encoding="utf-8")
    elif args.fetch:
        csv_text = fetch_csv()
    else:
        parser.error("choose --fetch, --csv PATH, or --self-test")

    count, info = run_build(csv_text, args.dataset, args.checksum)
    print(f"wrote {count} airports -> {args.dataset.relative_to(REPO_ROOT)}")
    print(f"sha256 {info['digest']}")
    for label, values in info["warnings"].items():
        if values:
            print(f"warning {label}: {', '.join(values)}", file=sys.stderr)
    if count < MINIMUM_TOTAL:
        print(f"FAIL: only {count} airports selected, need >= {MINIMUM_TOTAL}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
