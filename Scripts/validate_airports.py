#!/usr/bin/env python3
"""Validate the generated airport dataset.

Checks schema, uniqueness, geometry ranges, the closed region enum, regional minimums, expedition
outposts, header self-consistency, deterministic ordering, and the SHA-256 checksum sidecar.

Usage:
    python3 Scripts/validate_airports.py
    python3 Scripts/validate_airports.py --self-test
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
DATASET_PATH = REPO_ROOT / "Packages/AviationCore/Sources/AviationCore/Resources/airports.json"
CHECKSUM_PATH = REPO_ROOT / "Scripts/airports.sha256"

MINIMUM_TOTAL = 650

REGIONS = ("africa", "asia", "europe", "northAmerica", "oceania", "southAmerica")

GATE_LABELS = {
    "africa": "AF",
    "asia": "AS",
    "europe": "EU",
    "northAmerica": "NA",
    "southAmerica": "SA",
    "oceania": "OC",
}

REGION_MINIMUMS = {
    "africa": 90,
    "asia": 120,
    "europe": 140,
    "northAmerica": 115,
    "southAmerica": 70,
    "oceania": 50,
}

EXPEDITION_OUTPOSTS = (
    "LYR", "USH", "GOH", "IPC", "GPS", "PBH", "ZQN",
    "PPT", "NAN", "MRU", "SEZ", "SID", "ANC", "HNL",
)

REQUIRED_FIELDS = {
    "iata": str,
    "icao": str,
    "name": str,
    "city": str,
    "countryCode": str,
    "region": str,
    "latitude": float,
    "longitude": float,
    "elevationFt": int,
}

IATA_PATTERN = re.compile(r"^[A-Z]{3}$")
ICAO_PATTERN = re.compile(r"^([A-Z0-9]{4})?$")
COUNTRY_PATTERN = re.compile(r"^[A-Z]{2}$")
SHA_PATTERN = re.compile(r"^([0-9a-f]{64})\s+(\S.*)$")


def validate_dataset(text: str, checksum_text: str | None) -> list[str]:
    errors: list[str] = []

    try:
        document = json.loads(text)
    except json.JSONDecodeError as error:
        return [f"dataset is not valid JSON: {error}"]

    if not isinstance(document, dict):
        return ["dataset root must be an object"]

    for key in ("schemaVersion", "source", "attribution", "generatedBy", "count", "regionCounts", "airports"):
        if key not in document:
            errors.append(f"missing top-level key: {key}")
    if errors:
        return errors

    if document["schemaVersion"] != 1:
        errors.append(f"schemaVersion must be 1, found {document['schemaVersion']!r}")
    if "OurAirports" not in str(document["source"]):
        errors.append("source must attribute OurAirports")
    if "public domain" not in str(document["attribution"]):
        errors.append("attribution must state the public-domain OurAirports origin")

    airports = document["airports"]
    if not isinstance(airports, list):
        return errors + ["airports must be a list"]

    if document["count"] != len(airports):
        errors.append(f"header count {document['count']} != {len(airports)} records")

    if len(airports) < MINIMUM_TOTAL:
        errors.append(f"dataset holds {len(airports)} airports, need >= {MINIMUM_TOTAL}")

    if len(airports) >= 2:
        codes = [record.get("iata", "") for record in airports if isinstance(record, dict)]
        if codes != sorted(codes):
            errors.append("airports must be sorted by iata for stable diffs")

    seen: set[str] = set()
    region_counts: dict[str, int] = {region: 0 for region in REGIONS}
    for index, record in enumerate(airports):
        where = f"airports[{index}]"
        if not isinstance(record, dict):
            errors.append(f"{where} is not an object")
            continue
        if set(record) != set(REQUIRED_FIELDS):
            missing = sorted(set(REQUIRED_FIELDS) - set(record))
            extra = sorted(set(record) - set(REQUIRED_FIELDS))
            errors.append(f"{where} field mismatch (missing={missing}, extra={extra})")
            continue

        iata = record["iata"]
        if not isinstance(iata, str) or not IATA_PATTERN.match(iata):
            errors.append(f"{where} has an invalid iata {iata!r}")
        elif iata in seen:
            errors.append(f"{where} duplicates iata {iata}")
        else:
            seen.add(iata)

        icao = record["icao"]
        if not isinstance(icao, str) or not ICAO_PATTERN.match(icao):
            errors.append(f"{where} has an invalid icao {icao!r}")

        if not isinstance(record["name"], str) or not record["name"].strip():
            errors.append(f"{where} has an empty name")
        if not isinstance(record["city"], str):
            errors.append(f"{where} city must be a string")
        if not isinstance(record["countryCode"], str) or not COUNTRY_PATTERN.match(record["countryCode"]):
            errors.append(f"{where} has an invalid countryCode {record['countryCode']!r}")

        region = record["region"]
        if region not in REGIONS:
            errors.append(f"{where} has region {region!r} outside the closed AirportRegion enum")
        else:
            region_counts[region] += 1

        latitude = record["latitude"]
        longitude = record["longitude"]
        if not isinstance(latitude, (int, float)) or isinstance(latitude, bool):
            errors.append(f"{where} latitude must be numeric")
        elif not -90.0 <= float(latitude) <= 90.0:
            errors.append(f"{where} latitude {latitude} out of range")
        if not isinstance(longitude, (int, float)) or isinstance(longitude, bool):
            errors.append(f"{where} longitude must be numeric")
        elif not -180.0 <= float(longitude) <= 180.0:
            errors.append(f"{where} longitude {longitude} out of range")

        elevation = record["elevationFt"]
        if not isinstance(elevation, int) or isinstance(elevation, bool):
            errors.append(f"{where} elevationFt must be an integer")
        elif not -2000 <= elevation <= 20000:
            errors.append(f"{where} elevationFt {elevation} out of plausible range")

    for region, minimum in sorted(REGION_MINIMUMS.items()):
        actual = region_counts[region]
        if actual < minimum:
            errors.append(f"region {GATE_LABELS[region]} has {actual} airports, need >= {minimum}")

    declared = document["regionCounts"]
    if isinstance(declared, dict):
        for region in REGIONS:
            if declared.get(region) != region_counts[region]:
                errors.append(
                    f"header regionCounts[{region}] is {declared.get(region)!r}, computed {region_counts[region]}"
                )
    else:
        errors.append("regionCounts must be an object")

    for outpost in EXPEDITION_OUTPOSTS:
        if outpost not in seen:
            errors.append(f"expedition outpost {outpost} is missing")

    if checksum_text is None:
        errors.append("checksum sidecar is missing, so SHA-256 cannot be verified")
    else:
        match = SHA_PATTERN.match(checksum_text.strip())
        if match is None:
            errors.append("checksum sidecar must look like '<sha256>  <path>'")
        else:
            expected = match.group(1)
            actual = hashlib.sha256(text.encode("utf-8")).hexdigest()
            if expected != actual:
                errors.append(f"checksum mismatch: sidecar {expected[:12]}... != computed {actual[:12]}...")

    return errors


def self_test() -> int:
    failures: list[str] = []

    def check(condition: bool, label: str) -> None:
        if not condition:
            failures.append(label)

    def synthetic_dataset(scale: dict[str, int], outposts: bool = True) -> str:
        records: list[dict[str, Any]] = []
        counter = 0
        outpost_regions = {
            "LYR": "europe", "USH": "southAmerica", "GOH": "northAmerica", "IPC": "southAmerica",
            "GPS": "southAmerica", "PBH": "asia", "ZQN": "oceania", "PPT": "oceania",
            "NAN": "oceania", "MRU": "africa", "SEZ": "africa", "SID": "africa",
            "ANC": "northAmerica", "HNL": "northAmerica",
        }
        used: set[str] = set()

        def code() -> str:
            nonlocal counter
            while True:
                letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
                value = counter
                counter += 1
                candidate = letters[value % 26] + letters[(value // 26) % 26] + letters[(value // 676) % 26]
                if candidate not in used:
                    used.add(candidate)
                    return candidate

        for region in sorted(REGIONS):
            count = scale[region]
            placed_outposts = [c for c, r in outpost_regions.items() if r == region] if outposts else []
            for outpost in placed_outposts:
                used.add(outpost)
                records.append(
                    {
                        "city": "Outpost", "countryCode": "GB", "elevationFt": 10, "iata": outpost,
                        "icao": "", "latitude": 10.0, "longitude": 20.0, "name": f"{outpost} Outpost",
                        "region": region,
                    }
                )
            for _ in range(max(0, count - len(placed_outposts))):
                records.append(
                    {
                        "city": "City", "countryCode": "GB", "elevationFt": 10, "iata": code(),
                        "icao": "", "latitude": 10.0, "longitude": 20.0, "name": "Synthetic Field",
                        "region": region,
                    }
                )
        records.sort(key=lambda item: item["iata"])
        counts = {region: 0 for region in REGIONS}
        for record in records:
            counts[record["region"]] += 1
        document = {
            "attribution": "Airport data derived from OurAirports (https://ourairports.com/data/), public domain.",
            "count": len(records),
            "generatedBy": "self-test",
            "regionCounts": dict(sorted(counts.items())),
            "schemaVersion": 1,
            "source": "OurAirports airports.csv (public domain)",
            "airports": records,
        }
        return json.dumps(document, indent=1, sort_keys=True, ensure_ascii=False) + "\n"

    scale = {region: minimum + 15 for region, minimum in REGION_MINIMUMS.items()}
    clean = synthetic_dataset(scale)
    clean_checksum = f"{hashlib.sha256(clean.encode('utf-8')).hexdigest()}  {DATASET_PATH.name}\n"

    check(validate_dataset(clean, clean_checksum) == [], "clean synthetic dataset must pass")

    def mutated(transform: Any) -> str:
        document = json.loads(clean)
        transform(document)
        return json.dumps(document, indent=1, sort_keys=True, ensure_ascii=False) + "\n"

    cases: list[tuple[str, str]] = []

    duplicate = mutated(lambda doc: doc["airports"].append(dict(doc["airports"][0])))
    cases.append(("duplicate iata must fail", duplicate))

    def drop_outpost(doc: dict[str, Any]) -> None:
        doc["airports"] = [record for record in doc["airports"] if record["iata"] != "IPC"]
        doc["count"] = len(doc["airports"])
        doc["regionCounts"]["southAmerica"] -= 1

    cases.append(("missing outpost must fail", mutated(drop_outpost)))

    def shrink(doc: dict[str, Any]) -> None:
        doc["airports"] = doc["airports"][:400]
        doc["count"] = len(doc["airports"])
        doc["regionCounts"] = dict(sorted({region: 0 for region in REGIONS}.items()))

    cases.append(("dataset below the 650 minimum must fail", mutated(shrink)))

    def bad_region(doc: dict[str, Any]) -> None:
        doc["airports"][0]["region"] = "atlantis"
        doc["airports"] = sorted(doc["airports"], key=lambda item: item["iata"])

    cases.append(("region outside the enum must fail", mutated(bad_region)))

    def bad_latitude(doc: dict[str, Any]) -> None:
        doc["airports"][3]["latitude"] = 91.5

    cases.append(("out-of-range latitude must fail", mutated(bad_latitude)))

    def bad_longitude(doc: dict[str, Any]) -> None:
        doc["airports"][3]["longitude"] = -200.0

    cases.append(("out-of-range longitude must fail", mutated(bad_longitude)))

    def wrong_count(doc: dict[str, Any]) -> None:
        doc["count"] = len(doc["airports"]) + 3

    cases.append(("header count mismatch must fail", mutated(wrong_count)))

    def wrong_region_counts(doc: dict[str, Any]) -> None:
        doc["regionCounts"]["africa"] += 4

    cases.append(("header regionCounts mismatch must fail", mutated(wrong_region_counts)))

    def unsorted(doc: dict[str, Any]) -> None:
        doc["airports"] = list(reversed(doc["airports"]))

    cases.append(("unsorted airports must fail", mutated(unsorted)))

    def missing_field(doc: dict[str, Any]) -> None:
        del doc["airports"][7]["city"]

    cases.append(("missing schema field must fail", mutated(missing_field)))

    def bad_country(doc: dict[str, Any]) -> None:
        doc["airports"][9]["countryCode"] = "gb"

    cases.append(("lowercase countryCode must fail", mutated(bad_country)))

    def bad_elevation(doc: dict[str, Any]) -> None:
        doc["airports"][5]["elevationFt"] = "high"

    cases.append(("non-integer elevation must fail", mutated(bad_elevation)))

    def low_asia(doc: dict[str, Any]) -> None:
        kept: list[dict[str, Any]] = []
        for record in doc["airports"]:
            if record["region"] == "asia" and len([r for r in kept if r["region"] == "asia"]) >= 119:
                continue
            kept.append(record)
        doc["airports"] = sorted(kept, key=lambda item: item["iata"])
        doc["count"] = len(doc["airports"])
        doc["regionCounts"] = dict(sorted({r: len([x for x in kept if x["region"] == r]) for r in REGIONS}.items()))

    cases.append(("regional minimum shortfall must fail", mutated(low_asia)))

    for label, text in cases:
        errors = validate_dataset(text, f"{hashlib.sha256(text.encode('utf-8')).hexdigest()}  x.json\n")
        check(bool(errors), label)

    check(bool(validate_dataset(clean, None)), "missing checksum sidecar must fail")
    check(
        bool(validate_dataset(clean, "deadbeef  x.json\n")),
        "malformed checksum sidecar must fail",
    )
    check(
        bool(validate_dataset(clean, f"{'0' * 64}  x.json\n")),
        "wrong checksum must fail",
    )
    check(bool(validate_dataset("{ not json", clean_checksum)), "invalid JSON must fail")
    check(bool(validate_dataset('{"airports": []}', clean_checksum)), "missing headers must fail")
    check(
        not validate_dataset(synthetic_dataset(scale, outposts=False), clean_checksum) == [],
        "dataset without outposts must fail",
    )

    if failures:
        print(f"validate_airports.py --self-test: FAIL ({len(failures)} failing assertions)")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("validate_airports.py --self-test: PASS")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Validate the JetBatu airport dataset")
    parser.add_argument("--data", type=Path, default=DATASET_PATH)
    parser.add_argument("--checksum", type=Path, default=CHECKSUM_PATH)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args(argv)

    if args.self_test:
        return self_test()

    if not args.data.exists():
        print(f"FAIL: dataset missing at {args.data}", file=sys.stderr)
        print("Gate 2 is BLOCKED. Run Scripts/build_airports_json.py --fetch.", file=sys.stderr)
        return 1

    text = args.data.read_text(encoding="utf-8")
    checksum_text = args.checksum.read_text(encoding="utf-8") if args.checksum.exists() else None
    errors = validate_dataset(text, checksum_text)

    if errors:
        print(f"validate_airports.py: FAIL ({len(errors)} problems)")
        for error in errors:
            print(f"  - {error}")
        return 1

    document = json.loads(text)
    counts = " ".join(
        f"{GATE_LABELS[region]}={document['regionCounts'].get(region, 0)}" for region in sorted(REGIONS)
    )
    print(f"validate_airports.py: PASS ({document['count']} airports; {counts})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
