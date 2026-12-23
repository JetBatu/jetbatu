#!/usr/bin/env python3
"""Generate Packages/AviationCore/Sources/AviationCore/CountryCatalog.swift.

Country display names come from the authoritative ISO 3166-1 list (lukes/ISO-3166-Countries-with-Regional-Codes,
which mirrors the official ISO 3166 maintenance agency data); continent buckets come from the single region map in
Scripts/build_airports_json.py. A country code present in airports.json but absent from the ISO list aborts the
build, so no country name is ever invented.

    python3 Scripts/build_country_catalog.py --fetch
    python3 Scripts/build_country_catalog.py --iso-file /path/to/all.json
    python3 Scripts/build_country_catalog.py --self-test
"""

from __future__ import annotations

import argparse
import json
import sys
import urllib.request
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent
DATASET_PATH = REPO_ROOT / "Packages/AviationCore/Sources/AviationCore/Resources/airports.json"
OUTPUT_PATH = REPO_ROOT / "Packages/AviationCore/Sources/AviationCore/CountryCatalog.swift"

ISO_URLS = (
    "https://raw.githubusercontent.com/lukes/ISO-3166-Countries-with-Regional-Codes/master/all/all.json",
)

sys.path.insert(0, str(SCRIPT_DIR))
import build_airports_json as airports_builder  # noqa: E402


def fetch_iso_names() -> dict[str, str]:
    last_error: Exception | None = None
    for url in ISO_URLS:
        try:
            with urllib.request.urlopen(url, timeout=90) as response:
                return parse_iso(json.loads(response.read().decode("utf-8")))
        except Exception as error:  # noqa: BLE001 - reported below
            last_error = error
            print(f"warning: fetch failed for {url}: {error}", file=sys.stderr)
    raise SystemExit(f"BLOCKED: could not download the ISO 3166-1 list ({last_error})")


def parse_iso(
    document: list[dict[str, str]] | dict[str, object],
    require_complete: bool = True,
) -> dict[str, str]:
    if isinstance(document, dict) and "countries" in document:
        document = document["countries"]  # type: ignore[assignment]
    if not isinstance(document, list):
        raise SystemExit("ISO data must be a list of country records")
    names: dict[str, str] = {}
    for entry in document:
        code = str(entry.get("alpha-2", "")).strip().upper()
        name = str(entry.get("name", "")).strip()
        if len(code) == 2 and name:
            names[code] = name
    if require_complete and len(names) < 200:
        raise SystemExit(f"ISO data looks truncated: only {len(names)} country names")
    return names


def swift_escape(text: str) -> str:
    return text.replace("\\", "\\\\").replace('"', '\\"')


def render(names: dict[str, str], regions: dict[str, str], codes: list[str]) -> str:
    lines = [
        "import Foundation",
        "",
        "public enum AirportRegion: String, Codable, Sendable, CaseIterable {",
        "    case africa",
        "    case asia",
        "    case europe",
        "    case northAmerica",
        "    case oceania",
        "    case southAmerica",
        "}",
        "",
        "struct CountryRecord: Sendable {",
        "    let name: String",
        "    let region: AirportRegion",
        "}",
        "",
        "public enum CountryCatalog {",
        "    public static func name(for code: String) -> String? {",
        "        records[code.uppercased()]?.name",
        "    }",
        "",
        "    public static func continent(for code: String) -> AirportRegion? {",
        "        records[code.uppercased()]?.region",
        "    }",
        "",
        "    public static var knownCodes: [String] {",
        "        records.keys.sorted()",
        "    }",
        "",
        "    static let records: [String: CountryRecord] = [",
    ]
    for code in codes:
        name = names[code]
        region = regions[code]
        lines.append(f'        "{code}": CountryRecord(name: "{swift_escape(name)}", region: .{region}),')
    lines.append("    ]")
    lines.append("}")
    return "\n".join(lines) + "\n"


def build(iso_names: dict[str, str]) -> tuple[str, int]:
    dataset = json.loads(DATASET_PATH.read_text(encoding="utf-8"))
    codes = sorted({record["countryCode"] for record in dataset["airports"]})
    regions = airports_builder.country_region_map()

    unknown_iso = [code for code in codes if code not in iso_names]
    if unknown_iso:
        raise SystemExit(f"BLOCKED: no ISO 3166-1 name for {', '.join(unknown_iso)}; refusing to invent one")
    unknown_region = [code for code in codes if code not in regions]
    if unknown_region:
        raise SystemExit(f"unknown continent bucket for {', '.join(unknown_region)}")

    return render(iso_names, regions, codes), len(codes)


def self_test() -> int:
    failures: list[str] = []

    def check(condition: bool, label: str) -> None:
        if not condition:
            failures.append(label)

    sample_iso = parse_iso(
        [{"alpha-2": "GB", "name": "United Kingdom of Great Britain and Northern Ireland"},
         {"alpha-2": "CH", "name": 'Switzerland "Confoederatio"'}],
        require_complete=False,
    )
    check(sample_iso["GB"].startswith("United Kingdom"), "ISO alpha-2 codes are parsed")
    check(swift_escape(sample_iso["CH"]) == 'Switzerland \\"Confoederatio\\"', "quotes are escaped for Swift")

    truncated = [{"alpha-2": f"{index:02d}", "name": "X"} for index in range(10)]
    try:
        parse_iso(truncated)
        failures.append("truncated ISO data must be rejected")
    except SystemExit:
        pass

    regions = airports_builder.country_region_map()
    text = render(sample_iso, regions, ["CH", "GB"])
    check('"CH": CountryRecord(name: "Switzerland \\"Confoederatio\\"", region: .europe),' in text,
          "records render with region buckets")
    check(text.count("CountryRecord(") == 2, "one record per requested code")
    check(render(sample_iso, regions, ["CH", "GB"]) == text, "rendering is deterministic")
    check("public enum AirportRegion: String, Codable, Sendable, CaseIterable" in text,
          "the closed region enum is emitted")
    check("case southAmerica" in text, "all six regions are emitted")

    try:
        build({"GB": "United Kingdom"})
        failures.append("a country code without an ISO name must abort the build")
    except SystemExit:
        pass
    except FileNotFoundError:
        failures.append("airports.json is missing; run build_airports_json.py --fetch first")

    if failures:
        print(f"build_country_catalog.py --self-test: FAIL ({len(failures)} assertions)")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("build_country_catalog.py --self-test: PASS")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Generate CountryCatalog.swift from ISO 3166-1 data")
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--iso-file", type=Path)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--output", type=Path, default=OUTPUT_PATH, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.self_test:
        return self_test()

    if args.iso_file is not None:
        iso_names = parse_iso(json.loads(args.iso_file.read_text(encoding="utf-8")))
    elif args.fetch:
        iso_names = fetch_iso_names()
    else:
        parser.error("choose --fetch, --iso-file PATH, or --self-test")

    text, count = build(iso_names)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(text, encoding="utf-8")
    print(f"wrote {count} country records -> {args.output.relative_to(REPO_ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
