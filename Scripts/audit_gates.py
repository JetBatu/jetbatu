#!/usr/bin/env python3
"""Execute the JetBatu acceptance gates and write .artifacts/gates-report.json.

    python3 Scripts/audit_gates.py                 run every gate
    python3 Scripts/audit_gates.py --scope M0      run only the gates a milestone owns
    python3 Scripts/audit_gates.py --gate G0 G2    run specific gates
    python3 Scripts/audit_gates.py --self-test     prove the reporter and gate logic behave

Status values are exactly PASS, FAIL, or UNVERIFIED_REQUIRES_HARDWARE_OR_SIGNING.
A gate that cannot run in this environment is UNVERIFIED, never PASS.
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import platform
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Callable

REPO_ROOT = Path(__file__).resolve().parent.parent
ARTIFACTS = REPO_ROOT / ".artifacts"
REPORT_PATH = ARTIFACTS / "gates-report.json"

PASS = "PASS"
FAIL = "FAIL"
UNVERIFIED = "UNVERIFIED_REQUIRES_HARDWARE_OR_SIGNING"

MILESTONE_SCOPE: dict[str, tuple[str, ...]] = {
    "M0": ("G0", "G2"),
    "M1": ("G3",),
    "M2": ("G4",),
    "M3": ("G5", "G6", "G9", "G11", "G12"),
    "M4": ("G1", "G10"),
    "M5": ("G7", "G8", "G13", "G14", "G15"),
    "M6": ("G16",),
}

GATE_NAMES: dict[str, str] = {
    "G0": "Repo hygiene and auditor self-tests",
    "G1": "Four-platform unsigned build",
    "G2": "Global airport dataset",
    "G3": "Pure-Swift physics and timer",
    "G4": "Core Data, SQLite history and schema parity",
    "G5": "Legacy API audit",
    "G6": "Zero placeholders",
    "G7": "Accessibility and legacy device profile",
    "G8": "Pinned snapshot and layout matrix",
    "G9": "Personalization and icons",
    "G10": "Audio, haptics, strict mode and 8h Live Activity cap",
    "G11": "English-only localisation",
    "G12": "Legal suite and per-target privacy manifests",
    "G13": "Performance budgets",
    "G14": "Failure and edge state matrix",
    "G15": "Traceability",
    "G16": "App Store release kit",
}

PRIVACY_TARGETS = (
    "App/PrivacyInfo.xcprivacy",
    "Widgets/PrivacyInfo.xcprivacy",
    "Watch/PrivacyInfo.xcprivacy",
    "WatchWidgets/PrivacyInfo.xcprivacy",
)

LEGAL_PAGES = (
    "Docs/legal/privacy.html",
    "Docs/legal/terms.html",
    "Docs/legal/data-transparency.html",
    "Docs/legal/licenses.html",
    "Docs/legal/about.html",
)

APPSTORE_FILES = (
    "Docs/appstore/metadata.md",
    "Docs/appstore/keywords.md",
    "Docs/appstore/privacy-nutrition-label.md",
    "Docs/appstore/review-notes.md",
    "Docs/appstore/testflight-versioning.md",
    "ExportOptions.plist",
)

SECRET_PATTERNS = (
    re.compile(r"AKIA[0-9A-Z]{16}"),
    re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    re.compile(r"ghp_[A-Za-z0-9]{36}"),
    re.compile(r"sk-[A-Za-z0-9]{32,}"),
    re.compile(r"(?i)(api[_-]?key|secret[_-]?key|password)\s*[:=]\s*['\"][^'\"]{12,}['\"]"),
)


class GateResult:
    def __init__(self, gate: str, status: str, detail: str, log: str = "") -> None:
        self.gate = gate
        self.status = status
        self.detail = detail
        self.log = log

    def as_dict(self) -> dict[str, str]:
        return {
            "gate": self.gate,
            "name": GATE_NAMES[self.gate],
            "status": self.status,
            "detail": self.detail,
            "log": self.log,
        }


def run(command: list[str], timeout: int = 1800, cwd: Path | None = None) -> tuple[int, str]:
    try:
        completed = subprocess.run(
            command,
            cwd=str(cwd or REPO_ROOT),
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
    except FileNotFoundError:
        return 127, f"{command[0]} not found"
    except subprocess.TimeoutExpired:
        return 124, f"timed out after {timeout}s"
    return completed.returncode, (completed.stdout + completed.stderr).strip()


def shell(script: str, *arguments: str, timeout: int = 1800) -> tuple[int, str]:
    return run(["bash", str(REPO_ROOT / script), *arguments], timeout=timeout)


def read_evidence(name: str) -> dict | None:
    path = ARTIFACTS / name
    if not path.exists():
        return None
    try:
        loaded = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return None
    return loaded if isinstance(loaded, dict) else None


def write_log(name: str, content: str) -> str:
    ARTIFACTS.mkdir(parents=True, exist_ok=True)
    path = ARTIFACTS / f"{name}.log"
    path.write_text(content + "\n", encoding="utf-8")
    return str(path.relative_to(REPO_ROOT))


def missing(paths: list[str] | tuple[str, ...]) -> list[str]:
    return [path for path in paths if not (REPO_ROOT / path).exists()]


def swift_version() -> str | None:
    for candidate in ("swift", str(Path.home() / "swift/usr/bin/swift")):
        if shutil.which(candidate) or Path(candidate).exists():
            code, output = run([candidate, "--version"])
            if code == 0:
                return output.splitlines()[0] if output else "unknown"
    return None


def gate_g0() -> GateResult:
    required = ("README.md", "LICENSE", ".gitignore", ".swift-format", "CONSTITUTION.md", "GATES.md", "PROGRESS.md")
    absent = missing(required)
    if absent:
        return GateResult("G0", FAIL, f"missing governance files: {', '.join(absent)}")

    secrets: list[str] = []
    for path in REPO_ROOT.rglob("*"):
        if not path.is_file() or ".git" in path.parts or ".artifacts" in path.parts:
            continue
        if path.suffix not in {".md", ".swift", ".py", ".sh", ".yml", ".yaml", ".json", ".plist", ".html", ".ckdb"}:
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        for pattern in SECRET_PATTERNS:
            if pattern.search(text):
                secrets.append(str(path.relative_to(REPO_ROOT)))
                break
    if secrets:
        return GateResult("G0", FAIL, f"possible secret in: {', '.join(sorted(set(secrets)))}")

    audits = (
        ("Scripts/audit_legacy_apis.sh", "--self-test"),
        ("Scripts/audit_placeholders.sh", "--self-test"),
        ("Scripts/validate_airports.py", "--self-test"),
        ("Scripts/generate_app_icons.py", "--self-test"),
        ("Scripts/build_airports_json.py", "--self-test"),
        ("Scripts/build_country_catalog.py", "--self-test"),
        ("Scripts/build_localization.py", "--self-test"),
    )
    transcripts: list[str] = []
    for script, flag in audits:
        if script.endswith(".py"):
            code, output = run([sys.executable, str(REPO_ROOT / script), flag])
        else:
            code, output = shell(script, flag)
        transcripts.append(f"$ {script} {flag}\nexit={code}\n{output}")
        if code != 0:
            write_log("g0-auditor-self-tests", "\n\n".join(transcripts))
            return GateResult(
                "G0",
                FAIL,
                f"{script} {flag} exited {code}",
                "logfile: .artifacts/g0-auditor-self-tests.log",
            )
    log = write_log("g0-auditor-self-tests", "\n\n".join(transcripts))
    return GateResult("G0", PASS, "hygiene, secret scan and 7 auditor self-tests clean", f"logfile: {log}")


G1_TARGET_LOGS = (
    ("iOS", "g1-ios.log"),
    ("macOS", "g1-macos.log"),
    ("JetBatuWidgets", "g1-widgets.log"),
    ("JetBatuWatch", "g1-watch.log"),
    ("JetBatuWatchWidgets", "g1-watchwidgets.log"),
)

COMPILER_WARNING = re.compile(r"\.swift:\d+:\d+: warning: ")


def g1_log_failures(logs: dict[str, str]) -> list[str]:
    failures: list[str] = []
    for label, text in logs.items():
        if "BUILD SUCCEEDED" not in text:
            failures.append(f"{label} did not report BUILD SUCCEEDED")
        warnings = sorted(set(COMPILER_WARNING.findall(text)))
        if warnings:
            failures.append(f"{label} emitted {len(warnings)} compiler warnings")
    return failures


def gate_g1() -> GateResult:
    if sys.platform != "darwin":
        return GateResult(
            "G1",
            UNVERIFIED,
            "xcodebuild and xcodegen require macOS with Xcode 27 (or 26+); not available on "
            f"{platform.system()}",
        )
    if shutil.which("xcodegen") is None:
        return GateResult("G1", FAIL, "xcodegen is not installed on this macOS host")
    code, output = run(["xcodegen", "generate"])
    log = write_log("g1-xcodegen", output)
    if code != 0:
        return GateResult("G1", FAIL, "xcodegen generate failed", f"logfile: {log}")

    logs: dict[str, str] = {}
    for label, name in G1_TARGET_LOGS:
        path = ARTIFACTS / name
        if not path.exists():
            return GateResult(
                "G1",
                UNVERIFIED,
                f"xcodegen succeeded; no {name} build log in this run, so the five unsigned builds are unproven",
            )
        logs[label] = path.read_text(encoding="utf-8", errors="ignore")

    failures = g1_log_failures(logs)
    if failures:
        return GateResult("G1", FAIL, "; ".join(failures[:5]))
    total = sum(len(text) for text in logs.values())
    return GateResult(
        "G1",
        PASS,
        f"five unsigned target builds succeeded with zero compiler warnings on "
        f"{platform.system()} ({total // 1024} KB of build logs)",
        "artifact: .artifacts/g1-ios.log, g1-macos.log, g1-widgets.log, g1-watch.log, g1-watchwidgets.log",
    )


def gate_g2() -> GateResult:
    code, output = run([sys.executable, str(REPO_ROOT / "Scripts/validate_airports.py")])
    log = write_log("g2-airports", output)
    if code != 0:
        return GateResult("G2", FAIL, output.splitlines()[0] if output else "validate_airports failed", f"logfile: {log}")
    return GateResult("G2", PASS, output, f"logfile: {log}")


def gate_g3() -> GateResult:
    package = REPO_ROOT / "Packages/AviationCore"
    if not package.exists():
        return GateResult("G3", FAIL, "Packages/AviationCore is absent")
    swift = swift_version()
    if swift is None:
        return GateResult("G3", UNVERIFIED, "no Swift toolchain on PATH")
    code, output = run(["swift", "test", "--package-path", str(package)], timeout=1800)
    log = write_log("g3-aviationcore-tests", f"{swift}\n\n{output}")
    if code != 0:
        return GateResult("G3", FAIL, f"swift test failed on {swift}", f"logfile: {log}")
    summary = next((line.strip() for line in reversed(output.splitlines()) if "Executed" in line), "swift test passed")
    return GateResult("G3", PASS, f"{swift}; {summary}", f"logfile: {log}")


def gate_g4() -> GateResult:
    sources = REPO_ROOT / "Packages/CloudPersistence"
    if not sources.exists():
        return GateResult("G4", FAIL, "Packages/CloudPersistence is absent")
    if sys.platform != "darwin":
        return GateResult(
            "G4",
            UNVERIFIED,
            "Core Data, CloudKit and NSPersistentHistoryTracking require Apple frameworks; "
            f"cannot execute on {platform.system()}",
        )
    log_path = ARTIFACTS / "cloudpersistence-tests.log"
    if not log_path.exists():
        return GateResult(
            "G4",
            UNVERIFIED,
            "macOS detected; no cloudpersistence-tests.log in this run, so the Core Data suite is unproven",
        )
    text = log_path.read_text(encoding="utf-8", errors="ignore")
    executed = re.findall(r"Executed (\d+) tests?, with (\d+) failures?", text)
    if not executed:
        return GateResult("G4", FAIL, "cloudpersistence-tests.log carries no test execution summary")
    tests, failures = executed[-1]
    passed_names = set(re.findall(r"Test Case '-\[CloudPersistenceTests\.([A-Za-z]+) ", text))
    required = {"HistoryAndMigrationTests", "SchemaParityTests", "StoreTests", "ExportAndWipeTests"}
    absent = sorted(required - passed_names)
    if int(failures) != 0:
        return GateResult("G4", FAIL, f"{failures} CloudPersistence tests failed")
    if absent:
        return GateResult("G4", FAIL, f"the suite did not run: {', '.join(absent)}")
    if int(tests) < 40:
        return GateResult("G4", FAIL, f"only {tests} CloudPersistence tests ran, expected at least 40")
    return GateResult(
        "G4",
        PASS,
        f"{tests} CloudPersistence tests passed on {platform.system()}: in-memory and SQLite stores, "
        "persistent history, lightweight migration, model/schema parity, export and wipe",
        "artifact: .artifacts/cloudpersistence-tests.log",
    )


def gate_g5() -> GateResult:
    code, output = shell("Scripts/audit_legacy_apis.sh")
    log = write_log("g5-legacy-apis", output)
    if code != 0:
        return GateResult("G5", FAIL, output.splitlines()[0] if output else "legacy API violations", f"logfile: {log}")
    return GateResult("G5", PASS, output, f"logfile: {log}")


def gate_g6() -> GateResult:
    code, output = shell("Scripts/audit_placeholders.sh")
    log = write_log("g6-placeholders", output)
    if code != 0:
        return GateResult("G6", FAIL, output.splitlines()[0] if output else "placeholders found", f"logfile: {log}")
    return GateResult("G6", PASS, output, f"logfile: {log}")


def count_matches(pattern: str, root: str, suffixes: tuple[str, ...] = ("swift",)) -> int:
    matcher = re.compile(pattern)
    base = REPO_ROOT / root
    if not base.exists():
        return 0
    total = 0
    for path in base.rglob("*"):
        if not path.is_file() or path.suffix.lstrip(".") not in suffixes:
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        total += len(matcher.findall(text))
    return total


def gate_g7() -> GateResult:
    evidence = read_evidence("g7-accessibility.json")
    if evidence is None:
        return GateResult(
            "G7",
            UNVERIFIED,
            "no g7-accessibility.json yet: the accessibility suite runs as hosted app tests on the macOS runner",
        )
    checks = evidence.get("checks", [])
    if not checks:
        return GateResult("G7", FAIL, "g7-accessibility.json carries no checks")
    failed = [str(check.get("name")) for check in checks if not check.get("passed")]
    if failed or not evidence.get("all_passed"):
        return GateResult("G7", FAIL, f"accessibility checks failed: {', '.join(failed[:6])}")
    if len(checks) < 30:
        return GateResult("G7", FAIL, f"only {len(checks)} accessibility checks recorded, expected at least 30")
    return GateResult(
        "G7",
        PASS,
        f"{len(checks)} accessibility, contrast and device-profile checks passed as hosted app tests",
        "artifact: .artifacts/g7-accessibility.json",
    )


def gate_g8() -> GateResult:
    evidence = read_evidence("g8-snapshots.json")
    if evidence is None:
        return GateResult(
            "G8",
            UNVERIFIED,
            "no g8-snapshots.json yet: the pinned-simulator matrix runs in the macOS CI job",
        )
    snapshots = evidence.get("snapshots", [])
    if not snapshots:
        return GateResult("G8", FAIL, "g8-snapshots.json carries no snapshots")
    failed = [str(entry.get("file")) for entry in snapshots if not entry.get("passed")]
    if failed or not evidence.get("all_passed"):
        return GateResult("G8", FAIL, f"{len(failed)} snapshot assertions failed: {', '.join(failed[:5])}")
    layouts = sorted({str(entry.get("layout")) for entry in snapshots})
    if len(layouts) < 4:
        return GateResult("G8", FAIL, f"expected 4 pinned layouts, found {layouts}")
    screens = {str(entry.get("screen")) for entry in snapshots}
    if len(screens) < 7:
        return GateResult("G8", FAIL, f"expected every screen plus the theme sweep, found {sorted(screens)}")
    if int(evidence.get("theme_count", 0)) < 6:
        return GateResult("G8", FAIL, "the theme sweep does not cover all six cockpit themes")
    directory = ARTIFACTS / "g8-snapshots"
    pngs = sorted(directory.glob("*.png")) if directory.exists() else []
    if len(pngs) < len(snapshots):
        return GateResult("G8", FAIL, f"{len(pngs)} PNG files for {len(snapshots)} snapshot records")
    fitting = read_evidence("g8-viewthatfits.json")
    if fitting is None or not fitting.get("all_passed"):
        return GateResult("G8", FAIL, "the ViewThatFits compact-selection probe did not pass")
    macos = read_evidence("g8-macos-layout.json")
    if macos is None or not macos.get("all_passed"):
        return GateResult("G8", FAIL, "the macOS layout matrix did not pass")
    return GateResult(
        "G8",
        PASS,
        f"{len(snapshots)} deterministic snapshots over {len(layouts)} pinned layouts and 6 themes, "
        f"{len(pngs)} PNGs plus the macOS layout matrix",
        "artifact: .artifacts/g8-snapshots/",
    )


def gate_g9() -> GateResult:
    problems: list[str] = []
    icon_sets = {
        "App/Assets.xcassets/AppIcon.appiconset": 13,
        "App/Assets.xcassets/AppIcon-macOS.appiconset": 7,
    }
    for relative, minimum in icon_sets.items():
        directory = REPO_ROOT / relative
        if not directory.exists():
            problems.append(f"{relative} is missing")
            continue
        pngs = sorted(directory.glob("*.png"))
        if len(pngs) < minimum:
            problems.append(f"{relative} holds {len(pngs)} PNGs, need >= {minimum}")
        contents = directory / "Contents.json"
        if not contents.exists():
            problems.append(f"{relative}/Contents.json is missing")
    alternates = list((REPO_ROOT / "App/Resources/AltIcons").glob("AppIcon-*.png"))
    variant_names = {path.name.split("-")[1] for path in alternates}
    if len(variant_names) != 4:
        problems.append(f"expected 4 icon variants, found {sorted(variant_names)}")

    design = "Packages/CockpitDesign/Sources/CockpitDesign"
    themes = count_matches(r"case (terminalPaper|oledCockpit|radarEmerald)", design)
    covers = count_matches(r"case (paperNavy|leatherOxblood|linenSand|canvasOlive|boardSlate)", design)
    inks = count_matches(r"case (midnight|arterial|emerald|amber)\b", design)
    aircraft = count_matches(r"case (narrowbody|widebody|supersonic|turboprop)", design)
    if themes < 3:
        problems.append("theme palette enum not found in CockpitDesign")
    if covers < 5:
        problems.append(f"expected 5 passport covers, found {covers}")
    if inks < 4:
        problems.append(f"expected 4 stamp inks, found {inks}")
    if aircraft < 4:
        problems.append(f"expected 4 aircraft silhouettes, found {aircraft}")

    if problems:
        return GateResult("G9", FAIL, "; ".join(problems))
    return GateResult("G9", PASS, f"{len(alternates)} alternate icons across 4 variants, theme and cover enums present")


def gate_g10() -> GateResult:
    problems: list[str] = []
    info_plists = [path for path in (REPO_ROOT / "App").rglob("Info.plist")]
    if not info_plists:
        problems.append("App/Info.plist is missing")
    else:
        joined = "\n".join(path.read_text(encoding="utf-8", errors="ignore") for path in info_plists)
        if "audio" not in joined:
            problems.append("UIBackgroundModes does not include audio")
    if count_matches(r"AVAudioSourceNode", "Packages/AudioHaptics") == 0:
        problems.append("no AVAudioSourceNode procedural synthesis found")
    if count_matches(r"AVAudioSession", "Packages/AudioHaptics") == 0:
        problems.append("no AVAudioSession configuration found")
    if count_matches(r"liveActivityMaximumSeconds|8 \* 60 \* 60", "Packages/CockpitDesign") == 0:
        problems.append("no 8-hour Live Activity cap found")
    if count_matches(r"supportsHaptics|noOpFallbackReason", "Packages/AudioHaptics") == 0:
        problems.append("no CoreHaptics support probe with a safe fallback")
    if problems:
        return GateResult("G10", FAIL, "; ".join(problems))
    return GateResult("G10", PASS, "audio background mode, procedural synthesis and 8h cap present")


def gate_g11() -> GateResult:
    catalog = REPO_ROOT / "App/Resources/Localizable.xcstrings"
    if not catalog.exists():
        return GateResult("G11", FAIL, "App/Resources/Localizable.xcstrings is missing")
    try:
        document = json.loads(catalog.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        return GateResult("G11", FAIL, f"Localizable.xcstrings is not valid JSON: {error}")
    if document.get("sourceLanguage") != "en":
        return GateResult("G11", FAIL, f"sourceLanguage is {document.get('sourceLanguage')!r}, expected 'en'")
    locales: set[str] = set()
    for entry in document.get("strings", {}).values():
        locales.update(entry.get("localizations", {}).keys())
    if locales - {"en"}:
        return GateResult("G11", FAIL, f"unexpected locales present: {sorted(locales - {'en'})}")
    if not document.get("strings"):
        return GateResult("G11", FAIL, "the string catalog is empty")
    return GateResult("G11", PASS, f"single 'en' locale with {len(document['strings'])} keys")


def gate_g12() -> GateResult:
    problems: list[str] = []
    absent_privacy = missing(PRIVACY_TARGETS)
    if absent_privacy:
        problems.append(f"missing privacy manifests: {', '.join(absent_privacy)}")
    absent_legal = missing(LEGAL_PAGES)
    if absent_legal:
        problems.append(f"missing legal pages: {', '.join(absent_legal)}")

    for path in PRIVACY_TARGETS:
        target = REPO_ROOT / path
        if not target.exists():
            continue
        text = target.read_text(encoding="utf-8", errors="ignore")
        if "35F9.1" in text:
            problems.append(f"{path} declares 35F9.1 although systemUptime is banned")
        if "<true/>" in text and "NSPrivacyTracking" in text:
            if re.search(r"<key>NSPrivacyTracking</key>\s*<true/>", text):
                problems.append(f"{path} enables tracking")

    info_text = "\n".join(
        path.read_text(encoding="utf-8", errors="ignore") for path in (REPO_ROOT / "App").rglob("*.plist")
    )
    if info_text and "ITSAppUsesNonExemptEncryption" not in info_text:
        problems.append("ITSAppUsesNonExemptEncryption is not declared")

    legal_screens = count_matches(r"case (privacy|terms|dataTransparency|licenses|about)\b", "App")
    if legal_screens < 5:
        problems.append("the five in-app legal screens are not wired")
    disclaimer = count_matches(
        r"(?i)never use jetbatu for navigation|aviation safety|simulated durations",
        "App",
        suffixes=("swift", "xcstrings", "html"),
    )
    if disclaimer < 2:
        problems.append("aviation safety disclaimer copy not found in App sources")

    if problems:
        return GateResult("G12", FAIL, "; ".join(problems))
    return GateResult("G12", PASS, "5 legal screens, 4 privacy manifests, no tracking, encryption declaration clean")


PERF_BUDGETS = (
    ("search_p95_ms", "search_debug_ceiling_ms", 4.0, "search debug p95", "ms"),
    ("timer_drift_seconds", "timer_budget_seconds", 1.0, "timer drift", "s"),
    ("cockpit_memory_delta_mb", "memory_budget_mb", 150.0, "cockpit memory delta", "MB"),
)

RELEASE_SEARCH_BUDGET_MS = 1.0


def perf_breaches(evidence: dict) -> list[str]:
    breaches: list[str] = []
    for key, ceiling_key, default_budget, label, unit in PERF_BUDGETS:
        budget = float(evidence.get(ceiling_key, default_budget))
        value = float(evidence.get(key, budget * 10))
        if value >= budget:
            breaches.append(f"{label} {value:.3f} {unit} over the {budget:g} {unit} ceiling")
    return breaches


def gate_g13() -> GateResult:
    package = REPO_ROOT / "Packages/AviationCore"
    benchmark = package / "Tests/AviationCoreTests/AirportSearchTests.swift"
    if not benchmark.exists():
        return GateResult("G13", FAIL, "no search performance benchmark exists for the search p95 budget")
    swift = swift_version()
    if swift is None:
        return GateResult("G13", UNVERIFIED, "no Swift toolchain, so the release-mode benchmark cannot run")
    code, output = run(
        ["swift", "test", "-c", "release", "--package-path", str(package), "--filter", "AirportSearchTests"],
        timeout=1800,
    )
    log = write_log("g13-search-performance", f"{swift}\n\n{output}")
    if code != 0:
        return GateResult("G13", FAIL, "the release-mode search benchmark exceeded its budget", f"logfile: {log}")
    measured = re.findall(r"search p95 ([0-9.]+) ms", output)
    if not measured:
        return GateResult("G13", FAIL, "the release benchmark did not report its p95", f"logfile: {log}")
    release_p95 = float(measured[-1])
    if release_p95 >= RELEASE_SEARCH_BUDGET_MS:
        return GateResult(
            "G13",
            FAIL,
            f"release search p95 {release_p95:.4f} ms over the {RELEASE_SEARCH_BUDGET_MS:g} ms budget",
            f"logfile: {log}",
        )
    evidence = read_evidence("g13-perf.json")
    if evidence is None:
        return GateResult(
            "G13",
            UNVERIFIED,
            f"release search p95 {release_p95:.4f} ms passed; timer drift and cockpit memory need the hosted app tests",
            f"logfile: {log}",
        )
    breaches = perf_breaches(evidence)
    if breaches:
        return GateResult("G13", FAIL, f"budget breach: {'; '.join(breaches)}", f"logfile: {log}")
    drift = float(evidence.get("timer_drift_seconds", 0))
    memory = float(evidence.get("cockpit_memory_delta_mb", 0))
    debug_p95 = float(evidence.get("search_p95_ms", 0))
    return GateResult(
        "G13",
        PASS,
        f"release search p95 {release_p95:.4f} ms (budget {RELEASE_SEARCH_BUDGET_MS:g} ms), debug p95 "
        f"{debug_p95:.3f} ms, timer drift {drift:.6f} s, cockpit memory delta {memory:.1f} MB; "
        "legacy cold start stays a hardware check",
        "artifact: .artifacts/g13-perf.json + .artifacts/g13-search-performance.log",
    )


G14_REQUIRED = (
    "icloud-unavailable-detected",
    "quota-error-describes",
    "offline-search",
    "boarding-without-alerts",
    "recovery-stage",
    "clock-jump-detected",
    "partial-failure-session-kept",
)


def gate_g14() -> GateResult:
    evidence = read_evidence("g14-failure-matrix.json")
    if evidence is None:
        return GateResult(
            "G14",
            UNVERIFIED,
            "no g14-failure-matrix.json yet: the edge-state matrix runs as hosted app tests",
        )
    cases = evidence.get("cases", [])
    if not cases:
        return GateResult("G14", FAIL, "g14-failure-matrix.json carries no cases")
    failed = [str(case.get("name")) for case in cases if not case.get("passed")]
    if failed or not evidence.get("all_passed"):
        return GateResult("G14", FAIL, f"edge cases failed: {', '.join(failed[:6])}")
    names = {str(case.get("name")) for case in cases}
    absent = [name for name in G14_REQUIRED if name not in names]
    if absent:
        return GateResult("G14", FAIL, f"the matrix is missing required cases: {', '.join(absent)}")
    if len(cases) < 25:
        return GateResult("G14", FAIL, f"only {len(cases)} edge cases recorded, expected at least 25")
    return GateResult(
        "G14",
        PASS,
        f"{len(cases)} edge-state cases passed: signed-out, quota, offline, notifications, "
        "mid-flight recovery, clock jump and partial save",
        "artifact: .artifacts/g14-failure-matrix.json",
    )


def gate_g15() -> GateResult:
    requirements: set[str] = set()
    for path in sorted((REPO_ROOT / "SPEC").glob("*.md")):
        requirements.update(re.findall(r"REQ-[A-Z]+-\d{3}", path.read_text(encoding="utf-8")))
    traceability = REPO_ROOT / "TRACEABILITY.md"
    if not traceability.exists():
        return GateResult("G15", FAIL, "TRACEABILITY.md is missing")
    text = traceability.read_text(encoding="utf-8")
    traced = set(re.findall(r"REQ-[A-Z]+-\d{3}", text))
    orphans = sorted(requirements - traced)
    unknown = sorted(traced - requirements)
    if orphans:
        return GateResult("G15", FAIL, f"{len(orphans)} requirements have no trace entry: {', '.join(orphans[:8])}")
    if unknown:
        return GateResult("G15", FAIL, f"traceability references unknown requirements: {', '.join(unknown[:8])}")
    return GateResult("G15", PASS, f"all {len(requirements)} SPEC requirements traced with zero orphans")


G16_REQUIRED_COPY = {
    "Docs/appstore/metadata.md": (
        "JetBatu",
        "Where Focus Takes Flight",
        "Promotional Text",
        "Description",
        "Keywords",
        "Support URL",
        "Privacy Policy URL",
    ),
    "Docs/appstore/privacy-nutrition-label.md": ("Data Not Collected", "CA92.1", "1C8F.1", "tracking"),
    "Docs/appstore/review-notes.md": (
        "eight hour",
        "UIBackgroundModes",
        "CloudKit",
        "Aviation Safety Disclaimer",
    ),
    "Docs/appstore/testflight-versioning.md": ("MARKETING_VERSION", "CURRENT_PROJECT_VERSION"),
}

G16_BUNDLE_IDS = (
    "com.jetbatu.app",
    "com.jetbatu.app.widgets",
    "com.jetbatu.app.watchapp",
    "com.jetbatu.app.watchapp.widgets",
)


def g16_problems(root: Path) -> list[str]:
    problems: list[str] = []
    absent = [name for name in APPSTORE_FILES if not (root / name).exists()]
    if absent:
        problems.append(f"missing release artifacts: {', '.join(absent)}")
    if not (root / "ci_scripts/ci_post_clone.sh").exists():
        problems.append("ci_scripts/ci_post_clone.sh is missing")

    for name, needles in G16_REQUIRED_COPY.items():
        path = root / name
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8", errors="ignore").lower()
        for needle in needles:
            if needle.lower() not in text:
                problems.append(f"{name} does not mention '{needle}'")

    keywords_path = root / "Docs/appstore/keywords.md"
    if keywords_path.exists():
        line = next(
            (row for row in keywords_path.read_text(encoding="utf-8").splitlines() if row.startswith("KEYWORDS:")),
            None,
        )
        if line is None:
            problems.append("keywords.md carries no KEYWORDS: line")
        else:
            value = line[len("KEYWORDS:") :].strip()
            if len(value) > 100:
                problems.append(f"the keyword set is {len(value)} characters, over the 100 character limit")
            if len([term for term in value.split(",") if term.strip()]) < 5:
                problems.append("the keyword set carries fewer than five terms")

    export_path = root / "ExportOptions.plist"
    if export_path.exists():
        try:
            parsed = plistlib.loads(export_path.read_bytes())
        except Exception as error:  # noqa: BLE001 - reported as a gate failure
            problems.append(f"ExportOptions.plist is unreadable: {type(error).__name__}")
        else:
            if parsed.get("method") != "app-store":
                problems.append(f"ExportOptions.plist method is {parsed.get('method')!r}, expected 'app-store'")
            if not str(parsed.get("teamID", "")).strip():
                problems.append("ExportOptions.plist carries no teamID placeholder")
            profiles = parsed.get("provisioningProfiles", {})
            for bundle_id in G16_BUNDLE_IDS:
                if bundle_id not in profiles:
                    problems.append(f"ExportOptions.plist has no provisioning profile entry for {bundle_id}")

    post_clone = root / "ci_scripts/ci_post_clone.sh"
    if post_clone.exists() and "xcodegen" not in post_clone.read_text(encoding="utf-8", errors="ignore"):
        problems.append("ci_post_clone.sh never regenerates the project with xcodegen")

    return problems


def gate_g16() -> GateResult:
    problems = g16_problems(REPO_ROOT)
    if problems:
        return GateResult("G16", FAIL, "; ".join(problems[:5]))
    keywords = (REPO_ROOT / "Docs/appstore/keywords.md").read_text(encoding="utf-8")
    value = next(row[len("KEYWORDS:") :].strip() for row in keywords.splitlines() if row.startswith("KEYWORDS:"))
    return GateResult(
        "G16",
        PASS,
        f"{len(APPSTORE_FILES)} release artifacts validated: English metadata, {len(value)} character keyword set, "
        "privacy nutrition label, review notes, TestFlight runbook, ExportOptions with four bundle IDs, post-clone hook",
    )


GATE_RUNNERS: dict[str, Callable[[], GateResult]] = {
    "G0": gate_g0,
    "G1": gate_g1,
    "G2": gate_g2,
    "G3": gate_g3,
    "G4": gate_g4,
    "G5": gate_g5,
    "G6": gate_g6,
    "G7": gate_g7,
    "G8": gate_g8,
    "G9": gate_g9,
    "G10": gate_g10,
    "G11": gate_g11,
    "G12": gate_g12,
    "G13": gate_g13,
    "G14": gate_g14,
    "G15": gate_g15,
    "G16": gate_g16,
}


def execute(gates: list[str]) -> list[GateResult]:
    results: list[GateResult] = []
    for gate in gates:
        runner = GATE_RUNNERS.get(gate)
        if runner is None:
            results.append(GateResult(gate, FAIL, "unknown gate id"))
            continue
        try:
            results.append(runner())
        except Exception as error:  # noqa: BLE001 - reported as a failing gate
            results.append(GateResult(gate, FAIL, f"{type(error).__name__}: {error}"))
    return results


def summarise(results: list[GateResult]) -> dict[str, object]:
    counts = {PASS: 0, FAIL: 0, UNVERIFIED: 0}
    for result in results:
        counts[result.status] = counts.get(result.status, 0) + 1
    return {
        "generatedAt": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds"),
        "platform": f"{platform.system()} {platform.release()}",
        "python": platform.python_version(),
        "swift": swift_version(),
        "xcode": shutil.which("xcodebuild") or "absent",
        "summary": counts,
        "gates": [result.as_dict() for result in results],
    }


def print_board(results: list[GateResult]) -> None:
    for result in results:
        print(f"{result.gate:<4} {result.status:<42} {result.detail}")


def self_test() -> int:
    global ARTIFACTS

    failures: list[str] = []

    def check(condition: bool, label: str) -> None:
        if not condition:
            failures.append(label)

    check(set(GATE_NAMES) == set(GATE_RUNNERS), "every named gate has a runner")
    check(set(GATE_NAMES) == {f"G{index}" for index in range(17)}, "gates G0 through G16 are all declared")
    check(set(sum(MILESTONE_SCOPE.values(), ())) <= set(GATE_NAMES), "milestone scopes only reference real gates")
    check({PASS, FAIL, UNVERIFIED} == {"PASS", "FAIL", "UNVERIFIED_REQUIRES_HARDWARE_OR_SIGNING"},
          "status vocabulary is exactly the three documented values")

    temp = ARTIFACTS / "_selftest"
    temp.mkdir(parents=True, exist_ok=True)
    sample = [GateResult("G0", PASS, "ok"), GateResult("G1", UNVERIFIED, "no mac"), GateResult("G2", FAIL, "bad")]
    report = summarise(sample)
    check(report["summary"] == {PASS: 1, FAIL: 1, UNVERIFIED: 1}, "summary counts each status once")
    check(len(report["gates"]) == 3, "report carries every gate")
    check(report["gates"][0]["name"] == GATE_NAMES["G0"], "report embeds the gate name")
    encoded = json.dumps(report)
    check(UNVERIFIED in encoded, "unverified status survives JSON encoding")
    (temp / "sample.json").write_text(encoded, encoding="utf-8")
    check(json.loads((temp / "sample.json").read_text(encoding="utf-8"))["summary"][FAIL] == 1,
          "written report is valid JSON")

    unknown = execute(["G99"])
    check(unknown[0].status == FAIL, "an unknown gate fails rather than passing")

    if sys.platform != "darwin":
        for gate in ("G1", "G7", "G8", "G14"):
            check(
                GATE_RUNNERS[gate]().status == UNVERIFIED,
                f"{gate} must be UNVERIFIED on {platform.system()}, never PASS",
            )
        check(
            GATE_RUNNERS["G4"]().status != PASS,
            "G4 must never report PASS on a non-Apple platform, even when its sources exist",
        )

    for marker in ("35F9.1", "systemUptime"):
        check(marker not in "".join(PRIVACY_TARGETS), f"{marker} must not appear in the manifest list")

    saved_artifacts = ARTIFACTS
    evidence_root = Path(tempfile.mkdtemp(prefix="jetbatu-evidence-"))
    try:
        ARTIFACTS = evidence_root
        for gate in ("G7", "G8", "G14"):
            check(GATE_RUNNERS[gate]().status == UNVERIFIED, f"{gate} is UNVERIFIED with no evidence file")

        (evidence_root / "g7-accessibility.json").write_text(
            json.dumps(
                {
                    "checks": [{"name": f"check-{index}", "passed": True, "detail": "ok"} for index in range(30)],
                    "all_passed": True,
                }
            ),
            encoding="utf-8",
        )
        check(GATE_RUNNERS["G7"]().status == PASS, "a complete accessibility report passes G7")
        (evidence_root / "g7-accessibility.json").write_text(
            json.dumps({"checks": [{"name": "check-0", "passed": False, "detail": "bad"}], "all_passed": False}),
            encoding="utf-8",
        )
        check(GATE_RUNNERS["G7"]().status == FAIL, "a failing accessibility check fails G7")

        layouts = (
            "iphone-se-375x667",
            "iphone-large-430x932",
            "ipad-regular-1024x1366",
            "ipad-narrow-split-320x1024",
        )
        screens = (
            "onboarding",
            "boarding-pass",
            "live-cockpit",
            "passport-stamp",
            "logbook",
            "statistics",
            "cockpit-theme",
        )
        snapshots = [
            {"file": f"{screen}--{layout}.png", "layout": layout, "screen": screen, "passed": True}
            for screen in screens
            for layout in layouts
        ]
        folder = evidence_root / "g8-snapshots"
        folder.mkdir(parents=True, exist_ok=True)
        for entry in snapshots:
            (folder / entry["file"]).write_bytes(b"\x89PNG\r\n\x1a\n")
        (evidence_root / "g8-snapshots.json").write_text(
            json.dumps({"snapshots": snapshots, "theme_count": 6, "all_passed": True}), encoding="utf-8"
        )
        (evidence_root / "g8-viewthatfits.json").write_text(json.dumps({"all_passed": True}), encoding="utf-8")
        check(GATE_RUNNERS["G8"]().status == FAIL, "G8 fails while the macOS layout matrix is missing")
        (evidence_root / "g8-macos-layout.json").write_text(json.dumps({"all_passed": True}), encoding="utf-8")
        check(GATE_RUNNERS["G8"]().status == PASS, "the complete snapshot matrix passes G8")
        (evidence_root / "g8-viewthatfits.json").write_text(json.dumps({"all_passed": False}), encoding="utf-8")
        check(GATE_RUNNERS["G8"]().status == FAIL, "a failed ViewThatFits probe fails G8")

        cases = [{"name": name, "passed": True, "detail": "ok"} for name in G14_REQUIRED]
        (evidence_root / "g14-failure-matrix.json").write_text(
            json.dumps({"cases": cases, "all_passed": True}), encoding="utf-8"
        )
        check(GATE_RUNNERS["G14"]().status == FAIL, "G14 fails when the matrix lacks the required breadth")
        cases.extend({"name": f"filler-{index}", "passed": True, "detail": "ok"} for index in range(20))
        (evidence_root / "g14-failure-matrix.json").write_text(
            json.dumps({"cases": cases, "all_passed": True}), encoding="utf-8"
        )
        check(GATE_RUNNERS["G14"]().status == PASS, "the full edge-state matrix passes G14")
        cases[0]["passed"] = False
        (evidence_root / "g14-failure-matrix.json").write_text(
            json.dumps({"cases": cases, "all_passed": False}), encoding="utf-8"
        )
        check(GATE_RUNNERS["G14"]().status == FAIL, "a failing edge case fails G14")

        check(perf_breaches({"search_p95_ms": 0.2, "timer_drift_seconds": 0.1, "cockpit_memory_delta_mb": 40}) == [],
              "measurements inside the ceilings report no breach")
        check(len(perf_breaches({"search_p95_ms": 5.0, "timer_drift_seconds": 3.0,
                                 "cockpit_memory_delta_mb": 400})) == 3,
              "every exceeded ceiling is reported")
        check(perf_breaches({"search_p95_ms": 2.5, "search_debug_ceiling_ms": 2.0,
                             "timer_drift_seconds": 0.1, "cockpit_memory_delta_mb": 40}) != [],
              "the recorded debug ceiling is honoured rather than a hardcoded one")
        check(perf_breaches({}) != [], "missing measurements never pass the budgets")

        store_tree = Path(tempfile.mkdtemp(prefix="jetbatu-appstore-"))
        try:
            for relative in APPSTORE_FILES:
                target = store_tree / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                if relative.endswith(".plist"):
                    target.write_text(
                        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
                        "<plist version=\"1.0\"><dict>"
                        "<key>method</key><string>app-store</string>"
                        "<key>teamID</key><string>TEAM</string>"
                        "<key>provisioningProfiles</key><dict>"
                        + "".join(
                            f"<key>{bundle_id}</key><string>profile</string>" for bundle_id in G16_BUNDLE_IDS
                        )
                        + "</dict></dict></plist>\n",
                        encoding="utf-8",
                    )
                elif relative.endswith("keywords.md"):
                    target.write_text("KEYWORDS: focus,flight,study,logbook,passport\n", encoding="utf-8")
                else:
                    needles = G16_REQUIRED_COPY.get(relative, ())
                    target.write_text("\n".join([relative, *needles, "KEYWORDS: x"]), encoding="utf-8")
            hook = store_tree / "ci_scripts/ci_post_clone.sh"
            hook.parent.mkdir(parents=True, exist_ok=True)
            hook.write_text("xcodegen generate\n", encoding="utf-8")
            check(g16_problems(store_tree) == [], "a complete release kit passes the G16 content checks")
            (store_tree / "Docs/appstore/keywords.md").write_text(
                "KEYWORDS: " + ",".join(f"term{index}" for index in range(24)) + "\n", encoding="utf-8"
            )
            check(g16_problems(store_tree) != [], "an over-long keyword set fails the G16 content checks")
        finally:
            shutil.rmtree(store_tree, ignore_errors=True)

        clean = {label: "** BUILD SUCCEEDED **\n" for label, _ in G1_TARGET_LOGS}
        check(g1_log_failures(clean) == [], "five clean build logs pass the G1 log check")
        broken = dict(clean)
        broken["JetBatuWatch"] = "error: cannot find 'X' in scope\n** BUILD FAILED **"
        check(len(g1_log_failures(broken)) == 1, "a failed target breaks the G1 log check")
        noisy = dict(clean)
        noisy["iOS"] = "** BUILD SUCCEEDED **\n/Users/ci/Sources/App/Foo.swift:12:9: warning: unused variable\n"
        check(len(g1_log_failures(noisy)) == 1, "a compiler warning breaks the G1 log check")
        allow_listed = dict(clean)
        allow_listed["iOS"] = (
            "** BUILD SUCCEEDED **\n"
            "2026-12-23 13:04:29.324 appintentsmetadataprocessor[4893:20417] warning: Metadata extraction skipped.\n"
        )
        check(g1_log_failures(allow_listed) == [], "the appintents processor notice is allow-listed")
    finally:
        ARTIFACTS = saved_artifacts
        shutil.rmtree(evidence_root, ignore_errors=True)

    shutil.rmtree(temp, ignore_errors=True)

    if failures:
        print(f"audit_gates.py --self-test: FAIL ({len(failures)} assertions)")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("audit_gates.py --self-test: PASS")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Execute JetBatu acceptance gates")
    parser.add_argument("--gate", nargs="+", default=None, help="gate ids, e.g. G0 G2")
    parser.add_argument("--scope", choices=sorted(MILESTONE_SCOPE), help="run the gates a milestone owns")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--no-write", action="store_true", help="do not update gates-report.json")
    args = parser.parse_args(argv)

    if args.self_test:
        return self_test()

    if args.gate:
        gates = [gate.upper() for gate in args.gate]
    elif args.scope:
        gates = list(MILESTONE_SCOPE[args.scope])
    else:
        gates = list(GATE_NAMES)

    results = execute(gates)
    report = summarise(results)
    if not args.no_write:
        ARTIFACTS.mkdir(parents=True, exist_ok=True)
        REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print_board(results)
    counts = report["summary"]
    print()
    print(
        f"{counts[PASS]} PASS / {counts[FAIL]} FAIL / {counts[UNVERIFIED]} UNVERIFIED"
        f"  (report: {REPORT_PATH.relative_to(REPO_ROOT)})"
    )
    return 1 if counts[FAIL] else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
