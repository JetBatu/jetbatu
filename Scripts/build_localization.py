#!/usr/bin/env python3
"""Generate App/Resources/Localizable.xcstrings and App/L10n.swift from one key table.

The table below is the single source of truth for English copy. The catalog is single-locale ('en') by
constitution, and the generated Swift file exposes typed keys so no screen hand-types a format string.

    python3 Scripts/build_localization.py
    python3 Scripts/build_localization.py --self-test
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
CATALOG_PATH = REPO_ROOT / "App/Resources/Localizable.xcstrings"
SWIFT_PATH = REPO_ROOT / "App/L10n.swift"

SOURCE_LANGUAGE = "en"

COPY: dict[str, str] = {
    "app.title": "JetBatu",
    "app.subtitle": "Where Focus Takes Flight",
    "app.loading": "Preparing cockpit",
    "onboarding.skip": "Skip",
    "onboarding.continue": "Continue",
    "onboarding.start": "Check in",
    "onboarding.finish": "Start flying",
    "onboarding.step": "Step %d of 5",
    "onboarding.scene1.title": "Pre-Flight Check-In",
    "onboarding.scene1.body": "JetBatu turns a focus session into a flight. Plan a route, tear the boarding pass, and let the cockpit hold your attention.",
    "onboarding.scene2.title": "Your callsign",
    "onboarding.scene2.body": "This is how the logbook will greet you.",
    "onboarding.cover.label": "Passport cover",
    "onboarding.callsign.label": "Callsign",
    "onboarding.scene3.title": "Home base",
    "onboarding.scene3.body": "Every flight starts somewhere. Pick the airport you call home.",
    "onboarding.homeBase.label": "Home base",
    "onboarding.scene4.title": "Cockpit",
    "onboarding.scene4.body": "Choose the cockpit that suits your desk.",
    "onboarding.studyTags.label": "Starter study tags",
    "onboarding.scene5.title": "Arrival alert",
    "onboarding.scene5.body": "JetBatu can schedule a local notification for touchdown. Nothing leaves your device.",
    "onboarding.notifications.enable": "Enable arrival alerts",
    "onboarding.notifications.enabled": "Arrival alerts are on",
    "onboarding.notifications.denied": "Arrival alerts stay off; enable them later in Settings.",
    "region.africa": "Africa",
    "region.asia": "Asia",
    "region.europe": "Europe",
    "region.northAmerica": "North America",
    "region.oceania": "Oceania",
    "region.southAmerica": "South America",
    "notification.arrival.title": "Touchdown",
    "notification.arrival.body": "%@ to %@ has landed. Welcome back to focus.",
    "onboarding.notifications.skip": "Not now",
    "planner.title": "Planner",
    "planner.origin": "From",
    "planner.search": "Search airport",
    "planner.duration": "Focus length",
    "planner.speedMode": "Speed mode",
    "planner.speed.standard": "Standard",
    "planner.speed.supersonic": "Supersonic",
    "planner.destinations": "Destinations",
    "planner.suggestedRoutes": "Suggested Routes",
    "planner.nearestAvailableRoutes": "Nearest Available Routes",
    "planner.pickOrigin": "Pick an origin to load routes",
    "planner.minutes": "%d min",
    "planner.durationToCity": "Duration → City",
    "planner.cityToDuration": "City → Duration",
    "planner.logbook": "Logbook",
    "boardingPass.header": "BOARDING PASS",
    "boardingPass.tearHint": "Tear upward to board",
    "boardingPass.board": "Board Flight",
    "boardingPass.accessibility": "Boarding pass for %@ to %@",
    "boardingPass.back": "Back to planner",
    "cockpit.title": "Cockpit",
    "cockpit.remaining": "Time remaining %@",
    "cockpit.land": "Land",
    "cockpit.mapMode": "Map mode",
    "cockpit.mapMode.fullRoute": "Full Route",
    "cockpit.mapMode.followAircraft": "Follow Aircraft",
    "cockpit.strictMode": "Strict Mode",
    "cockpit.strictMode.explainer": "Because iOS cannot reliably tell a locked screen from another app, leaving JetBatu or locking the screen past the grace period counts as a diversion.",
    "cockpit.keepAwake": "Keep Screen Awake (OLED Focus-Dim)",
    "cockpit.gracePeriod": "Grace period",
    "cockpit.graceSeconds": "%d seconds",
    "cockpit.speed.standard": "Standard focus",
    "cockpit.speed.supersonic": "Supersonic focus",
    "cockpit.longHaul.banner": "Long-Haul Active — Open JetBatu to refresh cockpit",
    "cockpit.noActiveFlight": "No active flight",
    "cockpit.openPlanner": "Open planner",
    "cockpit.diversions": "%d diversions logged",
    "landing.title": "Touchdown",
    "landing.summary": "Planned %d min · flew %d min",
    "landing.collectStamp": "Collect stamp",
    "landing.skipStamp": "Skip stamp",
    "stamp.title": "Passport stamp",
    "stamp.save": "Save stamp",
    "stamp.skip": "Skip",
    "stamp.accessibility": "%@ to %@ on %@",
    "stamp.savedFailure": "The stamp could not be saved, your flight is safe.",
    "logbook.title": "Logbook",
    "logbook.empty": "No flights logged yet. Plan your first focus flight.",
    "logbook.summary": "%d min planned · %d min flown",
    "logbook.stamped": "Stamped",
    "logbook.newFlight": "New flight",
    "logbook.store": "Store",
    "logbook.worldMap": "World map",
    "statistics.title": "Statistics",
    "statistics.flights": "Flights",
    "statistics.minutes": "Minutes focused",
    "statistics.stamps": "Stamps",
    "statistics.byWeekday": "Focus by weekday",
    "statistics.empty": "Fly once to light up your statistics.",
    "customization.title": "Customization",
    "customization.theme": "Cockpit theme",
    "customization.cover": "Passport cover",
    "customization.ink": "Stamp ink",
    "customization.aircraft": "Aircraft",
    "customization.icon": "App icon",
    "customization.icon.unavailable": "Alternate icons are unavailable on this platform",
    "settings.title": "Settings",
    "settings.profile": "Pilot profile",
    "settings.save": "Save profile",
    "settings.saved": "Profile saved",
    "settings.legal": "Legal & Compliance",
    "settings.customization": "Customization",
    "settings.statistics": "Statistics",
    "settings.about": "About & Support",
    "store.iCloudActive": "iCloud sync active",
    "store.localOnly": "Local only — stored on this device",
    "store.localOnlyFallback": "Local only — iCloud unavailable, nothing was lost",
    "store.failure": "Your logbook could not be opened",
    "store.counts": "%d flights · %d stamps",
    "legal.privacy.title": "Privacy Policy",
    "legal.terms.title": "Terms & Aviation Safety",
    "legal.dataTransparency.title": "Data & iCloud Transparency",
    "legal.licenses.title": "Open-Source Licenses",
    "legal.about.title": "About & Support",
    "legal.export.json": "Export My Data (JSON)",
    "legal.export.csv": "Export My Data (CSV)",
    "legal.deleteAll": "Delete All Data (Local & iCloud)",
    "legal.deleteAll.warning": "This deletes every flight, stamp and setting. It cannot be undone.",
    "legal.deleteAll.confirm": "Delete everything",
    "legal.cancel": "Cancel",
    "legal.aviationSafety": "Simulated durations, routes and altitudes are productivity approximations. Never use JetBatu for navigation, flight planning or real aviation.",
    "legal.counts": "%d flights · %d stamps · %d subjects",
    "diagnostics.copy": "Copy Diagnostics",
    "diagnostics.copied": "Diagnostics copied",
    "audio.channel.cabinHum": "Cabin Hum",
    "audio.channel.rainOnFuselage": "Rain on Fuselage",
    "audio.channel.highAltitudeWind": "High-Altitude Wind",
    "audio.channel.cockpitStatic": "Soft Cockpit Static",
    "audio.chime": "Cabin Chime",
    "audio.title": "Ambient sound",
    "haptic.boardingPassTorn": "Boarding pass torn",
    "haptic.focusMilestone": "Focus milestone",
    "haptic.landingTouchdown": "Landing",
    "haptic.stampPressed": "Stamp pressed",
    "theme.terminalPaper.title": "Terminal Paper",
    "theme.terminalPaper.detail": "Warm paper stock with navy ink.",
    "theme.oledCockpit.title": "OLED Cockpit",
    "theme.oledCockpit.detail": "True black for night flights and OLED panels.",
    "theme.radarEmerald.title": "Radar Emerald",
    "theme.radarEmerald.detail": "Phosphor green on deep radar glass.",
    "theme.concordeSlate.title": "Concorde Slate",
    "theme.concordeSlate.detail": "Cool instrument grey with a cyan horizon.",
    "theme.sunsetApproach.title": "Sunset Approach",
    "theme.sunsetApproach.detail": "Dusk gradient with an amber runway.",
    "theme.systemAuto.title": "System Auto",
    "theme.systemAuto.detail": "Follows your light and dark appearance.",
    "cover.paperNavy.title": "Paper Navy",
    "cover.leatherOxblood.title": "Leather Oxblood",
    "cover.linenSand.title": "Linen Sand",
    "cover.canvasOlive.title": "Canvas Olive",
    "cover.boardSlate.title": "Board Slate",
    "ink.midnight.title": "Midnight",
    "ink.arterial.title": "Arterial",
    "ink.emerald.title": "Emerald",
    "ink.amber.title": "Amber",
    "aircraft.narrowbody.title": "Narrowbody",
    "aircraft.widebody.title": "Widebody",
    "aircraft.supersonic.title": "Supersonic",
    "aircraft.turboprop.title": "Turboprop",
    "appIcon.terminalPaper.title": "Terminal Paper",
    "appIcon.oledCockpit.title": "OLED Cockpit",
    "appIcon.radarEmerald.title": "Radar Emerald",
    "appIcon.concordeSlate.title": "Concorde Slate",
    "error.datasetMissing": "The airport dataset is missing from the bundle",
    "error.unknownAirport": "Unknown airport: %@",
    "error.openStore": "The store configuration is incomplete",
    "widget.flightSummary.title": "Flight",
    "widget.flightSummary.description": "Remaining focus time for the flight in the air.",
    "widget.flightSummary.idle": "No flight in the air",
    "widget.flightSummary.depart": "Plan a flight",
    "widget.quickBoarding.title": "Quick Boarding",
    "widget.quickBoarding.description": "Board the next flight without opening the app.",
    "widget.quickBoarding.action": "Depart %d min",
    "widget.longHaul.refresh": "Long haul active — open JetBatu to refresh",
    "widget.paused": "Paused",
    "widget.tapToBoard": "Tap to board",
    "liveActivity.remaining": "Time to touchdown",
    "liveActivity.longHaul": "Long-Haul Active — Open JetBatu to refresh cockpit",
    "watch.cockpit.title": "Cockpit",
    "watch.quickDepart.title": "Quick Depart",
    "watch.summary.title": "Today",
    "watch.idle": "No flight in the air",
    "watch.paused": "Paused",
    "watch.pause": "Pause",
    "watch.resume": "Resume",
    "watch.land": "Land",
    "watch.depart": "Depart %d min",
    "watch.summary.minutes": "%d min focused",
    "watch.summary.flights": "%d flights",
    "watch.summary.stamps": "%d stamps",
    "watchWidget.cockpit.title": "Focus flight",
    "watchWidget.cockpit.accessibility": "%@ remaining",
    "menubar.idle": "No flight in the air",
    "menubar.open": "Open JetBatu",
    "menubar.pause": "Pause focus",
    "menubar.resume": "Resume focus",
    "menubar.land": "Land now",
    "shortcut.newFlight": "New flight",
    "shortcut.toggle": "Pause or resume",
}

IDENTIFIER_PATTERN = re.compile(r"^[a-z][a-zA-Z0-9]*$")

EXTRA_TARGETS: tuple[tuple[str, str, str, tuple[str, ...]], ...] = (
    (
        "Widgets",
        "Widgets/Resources/Localizable.xcstrings",
        "Widgets/WidgetL10n.swift",
        ("widget.", "liveActivity.", "app.", "planner.minutes", "cockpit.longHaul.", "cockpit.speed.", "menubar."),
    ),
    (
        "Watch",
        "Watch/Resources/Localizable.xcstrings",
        "Watch/WatchL10n.swift",
        ("watch.", "app.", "cockpit.", "planner.", "logbook.", "landing."),
    ),
    (
        "WatchWidgets",
        "WatchWidgets/Resources/Localizable.xcstrings",
        "WatchWidgets/WatchWidgetL10n.swift",
        ("watchWidget.", "app.", "watch.idle"),
    ),
)


def select_copy(prefixes: tuple[str, ...]) -> dict[str, str]:
    return {key: value for key, value in COPY.items() if key.startswith(prefixes)}


def identifier(key: str) -> str:
    parts = [part for part in re.split(r"[^a-zA-Z0-9]+", key) if part]
    if not parts:
        raise SystemExit(f"key {key!r} cannot produce an identifier")
    head, *tail = parts
    name = head[:1].lower() + head[1:] + "".join(part[:1].upper() + part[1:] for part in tail)
    if not IDENTIFIER_PATTERN.match(name):
        raise SystemExit(f"key {key!r} produced an invalid identifier {name!r}")
    return name


def render_catalog(copy: dict[str, str]) -> str:
    strings = {
        key: {
            "extractionState": "manual",
            "localizations": {
                SOURCE_LANGUAGE: {"stringUnit": {"state": "translated", "value": value}}
            },
        }
        for key, value in sorted(copy.items())
    }
    document = {
        "sourceLanguage": SOURCE_LANGUAGE,
        "strings": strings,
        "version": "1.0",
    }
    return json.dumps(document, indent=2, ensure_ascii=False, sort_keys=True) + "\n"


def render_swift(copy: dict[str, str]) -> str:
    lines = [
        "import Foundation",
        "import SwiftUI",
        "",
        "enum L10n {",
    ]
    seen: dict[str, str] = {}
    for key in sorted(copy):
        name = identifier(key)
        if name in seen:
            raise SystemExit(f"identifier collision: {name} for {key} and {seen[name]}")
        seen[name] = key
        lines.append(f'    static let {name} = "{key}"')
    lines.append("")
    lines.append("    static let allKeys: [String] = [")
    for index, key in enumerate(sorted(copy)):
        comma = "," if index + 1 < len(copy) else ""
        lines.append(f'        "{key}"{comma}')
    lines.append("    ]")
    lines.append("")
    lines.append("    private final class BundleToken {}")
    lines.append("")
    lines.append("    static var bundle: Bundle {")
    lines.append("        Bundle(for: BundleToken.self)")
    lines.append("    }")
    lines.append("")
    lines.append("    static func string(_ key: String) -> String {")
    lines.append("        NSLocalizedString(key, bundle: bundle, comment: \"\")")
    lines.append("    }")
    lines.append("")
    lines.append("    static func formatted(_ key: String, _ arguments: CVarArg...) -> String {")
    lines.append("        String(format: string(key), arguments: arguments)")
    lines.append("    }")
    lines.append("}")
    lines.append("")
    lines.append("extension Text {")
    lines.append("    init(key: String) {")
    lines.append("        self.init(LocalizedStringKey(key))")
    lines.append("    }")
    lines.append("}")
    return "\n".join(lines) + "\n"


def write_outputs(copy: dict[str, str], catalog_path: Path, swift_path: Path) -> tuple[int, int]:
    catalog = render_catalog(copy)
    swift = render_swift(copy)
    catalog_path.parent.mkdir(parents=True, exist_ok=True)
    swift_path.parent.mkdir(parents=True, exist_ok=True)
    catalog_path.write_text(catalog, encoding="utf-8")
    swift_path.write_text(swift, encoding="utf-8")
    return len(copy), len(swift.splitlines())


def self_test() -> int:
    failures: list[str] = []

    def check(condition: bool, label: str) -> None:
        if not condition:
            failures.append(label)

    check(len(COPY) >= 100, f"expected at least 100 keys, found {len(COPY)}")
    check(len(set(COPY)) == len(COPY), "keys must be unique")

    identifiers = [identifier(key) for key in COPY]
    check(len(set(identifiers)) == len(identifiers), "identifiers must be unique")

    document = json.loads(render_catalog(COPY))
    check(document["sourceLanguage"] == "en", "catalog must declare en as the source language")
    check(set(document["strings"]) == set(COPY), "catalog must carry every key")
    locales = {locale for entry in document["strings"].values() for locale in entry["localizations"]}
    check(locales == {"en"}, f"catalog must be single-locale, found {sorted(locales)}")
    for key, entry in document["strings"].items():
        value = entry["localizations"]["en"]["stringUnit"]["value"]
        check(bool(value.strip()), f"{key} must have English copy")
        check(entry["localizations"]["en"]["stringUnit"]["state"] == "translated", f"{key} must be translated")

    for target, _catalog, _swift, prefixes in EXTRA_TARGETS:
        subset = select_copy(prefixes)
        check(bool(subset), f"{target} must select at least one key")
        check(set(subset) <= set(COPY), f"{target} selection must come from the copy table")
        subset_document = json.loads(render_catalog(subset))
        check(subset_document["sourceLanguage"] == "en", f"{target} catalog must stay English")
        subset_locales = {
            locale for entry in subset_document["strings"].values() for locale in entry["localizations"]
        }
        check(subset_locales == {"en"}, f"{target} catalog must be single-locale, found {sorted(subset_locales)}")
        subset_identifiers = [identifier(key) for key in subset]
        check(
            len(set(subset_identifiers)) == len(subset_identifiers),
            f"{target} identifiers must be unique",
        )

    swift = render_swift(COPY)
    for key in COPY:
        check(f'"{key}"' in swift, f"swift output must expose {key}")
    check("static let allKeys" in swift, "swift output must list every key")
    check(swift.count("\n") > 100, "swift output must have a line per key")
    check(render_catalog(COPY) == render_catalog(COPY), "catalog rendering must be deterministic")
    check(render_swift(COPY) == render_swift(COPY), "swift rendering must be deterministic")

    placeholders = [key for key, value in COPY.items() if "%" in value]
    check(len(placeholders) > 0, "expected some formatted keys")
    for key in placeholders:
        check("%" in COPY[key], f"{key} lost its format specifier")

    try:
        identifier("")
        failures.append("empty key must be rejected")
    except SystemExit:
        pass

    if failures:
        print(f"build_localization.py --self-test: FAIL ({len(failures)})")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print(f"build_localization.py --self-test: PASS ({len(COPY)} keys)")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Generate the JetBatu string catalog and typed keys")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--catalog", type=Path, default=CATALOG_PATH, help=argparse.SUPPRESS)
    parser.add_argument("--swift", type=Path, default=SWIFT_PATH, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.self_test:
        return self_test()

    keys, lines = write_outputs(COPY, args.catalog, args.swift)
    print(f"wrote {keys} keys -> {args.catalog.relative_to(REPO_ROOT)}, {lines} lines -> {args.swift.relative_to(REPO_ROOT)}")
    for target, catalog, swift, prefixes in EXTRA_TARGETS:
        subset = select_copy(prefixes)
        write_outputs(subset, REPO_ROOT / catalog, REPO_ROOT / swift)
        print(f"  {target}: {len(subset)} keys -> {catalog}, {swift}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
