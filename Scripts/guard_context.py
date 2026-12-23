#!/usr/bin/env python3
"""Preprocessor-context guard checker used by Scripts/audit_legacy_apis.sh.

Reads Swift file paths on stdin and prints "path<TAB>line<TAB>message" for every platform-only API
that is not inside a matching active `#if os(...)` block. `#else` and `#elseif` branches are treated as
negated, so an API in the wrong branch is a violation rather than a false pass.
"""

from __future__ import annotations

import sys
from pathlib import Path

PLATFORM_RULES: dict[str, tuple[str, ...]] = {
    "iOS": (
        "AVAudioSession",
        "UIImpactFeedbackGenerator",
        "UIScreen.main",
        "UIApplication.shared",
        "Activity.request",
        "import ActivityKit",
        "isIdleTimerDisabled",
    ),
    "macOS": (
        "NSApplication.shared",
        "MenuBarExtra",
        "import AppKit",
    ),
    "watchOS": (
        "WKInterfaceDevice",
    ),
}

DIRECTIVE_PREFIXES = ("#if ", "#if\t", "#ifdef", "#ifndef", "#elseif", "#else", "#endif")


def active_stack(previous: list[str], line: str) -> list[str]:
    stripped = line.strip()
    for prefix in DIRECTIVE_PREFIXES:
        if stripped.startswith(prefix):
            if prefix == "#endif":
                return previous[:-1] if previous else []
            if prefix in ("#else", "#elseif"):
                if not previous:
                    return previous
                negated = f"!({previous[-1]})"
                if prefix == "#elseif":
                    negated = f"{negated} && {stripped[len('#elseif'):].strip()}"
                return previous[:-1] + [negated]
            condition = stripped[len(prefix):].strip()
            return previous + [condition]
    return previous


def check(path: Path) -> list[str]:
    violations: list[str] = []
    stack: list[str] = []
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError as error:
        return [f"{path}\t0\tcannot read file: {error}"]
    context = ""
    for number, line in enumerate(text.splitlines(), start=1):
        stack = active_stack(stack, line)
        context = " && ".join(stack)
        for platform, needles in PLATFORM_RULES.items():
            for needle in needles:
                if needle not in line:
                    continue
                guard = f"os({platform})"
                if guard in context:
                    continue
                violations.append(
                    f"{path}\t{number}\tuses {needle} without an active #if {guard} guard"
                )
    return violations


def main() -> int:
    raw_paths = sys.argv[1:] if len(sys.argv) > 1 else [raw for raw in sys.stdin]
    paths = [Path(raw.strip()) for raw in raw_paths if raw.strip()]
    for path in paths:
        for violation in check(path):
            print(violation)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
