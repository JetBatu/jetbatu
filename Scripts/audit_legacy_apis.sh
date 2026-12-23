#!/usr/bin/env bash
# JetBatu legacy/deployment-target API audit (Gate G5).
#
#   bash Scripts/audit_legacy_apis.sh              audit the repository
#   bash Scripts/audit_legacy_apis.sh --root PATH  audit a different tree
#   bash Scripts/audit_legacy_apis.sh --self-test  prove the auditor fails on broken fixtures
#
# Exit code 0 means zero violations.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT="$DEFAULT_ROOT"
FAILURES=0
VIOLATIONS=()
AVAILABLE_WINDOW=25

fail() {
  VIOLATIONS+=("$1")
  FAILURES=$((FAILURES + 1))
}

source_files() {
  find "$ROOT" \
    \( -name .git -o -name .artifacts -o -name .build -o -name DerivedData -o -name .swiftpm \
       -o -name __pycache__ -o -name Scripts \) -prune -o \
    -type f \( -name '*.swift' -o -name '*.plist' -o -name 'project.yml' \) -print 2>/dev/null | sort
}

swift_files() {
  source_files | grep -E '\.swift$' || true
}

relative() {
  printf '%s' "${1#"$ROOT"/}"
}

run_on_files() {
  local -a targets=()
  local entry
  while IFS= read -r entry; do
    [ -n "$entry" ] && targets+=("$entry")
  done
  [ "${#targets[@]}" -eq 0 ] && return 0
  "$@" "${targets[@]}"
}

scan_banned() {
  local token="$1"
  local description="$2"
  local file line
  while IFS=: read -r file line _; do
    [ -z "${file:-}" ] && continue
    fail "$(relative "$file"):$line uses banned $description ($token)"
  done < <(source_files | run_on_files grep -nF -- "$token" 2>/dev/null || true)
}

scan_banned_swift() {
  local token="$1"
  local description="$2"
  local file line
  while IFS=: read -r file line _; do
    [ -z "${file:-}" ] && continue
    fail "$(relative "$file"):$line uses banned $description ($token)"
  done < <(swift_files | run_on_files grep -nF -- "$token" 2>/dev/null || true)
}

scan_banned_pattern() {
  local pattern="$1"
  local description="$2"
  local file line
  while IFS=: read -r file line _; do
    [ -z "${file:-}" ] && continue
    fail "$(relative "$file"):$line uses banned $description"
  done < <(swift_files | run_on_files grep -nE -- "$pattern" 2>/dev/null || true)
}

scan_core_purity() {
  local core="$ROOT/Packages/AviationCore"
  [ -d "$core" ] || return 0
  local module file line
  for module in CoreLocation MapKit UIKit AppKit SwiftUI CoreData CloudKit; do
    while IFS=: read -r file line _; do
      [ -z "${file:-}" ] && continue
      fail "$(relative "$file"):$line imports $module inside AviationCore"
    done < <(find "$core" -type f -name '*.swift' -print 2>/dev/null \
      | run_on_files grep -nE "^[[:space:]]*import[[:space:]]+$module\b" 2>/dev/null || true)
  done
}

scan_platform_guards() {
  local file line message
  while IFS=$'\t' read -r file line message; do
    [ -z "${file:-}" ] && continue
    fail "$(relative "$file"):$line $message"
  done < <(
    swift_files | run_on_files python3 "$SCRIPT_DIR/guard_context.py" 2>/dev/null || true
  )
}

scan_available_guards() {
  local description="$1"
  local guard_spec="$2"
  shift 2
  [ "${1:-}" = "--" ] && shift
  local needle file line start matched guard
  local -a accepted=()
  IFS='|' read -r -a accepted <<< "$guard_spec"
  for needle in "$@"; do
    while IFS=: read -r file line _; do
      [ -z "${file:-}" ] && continue
      start=$((line - AVAILABLE_WINDOW))
      [ "$start" -lt 1 ] && start=1
      matched=0
      for guard in "${accepted[@]}"; do
        if sed -n "${start},${line}p" "$file" | grep -qF -- "$guard"; then
          matched=1
          break
        fi
      done
      if [ "$matched" -eq 0 ]; then
        fail "$(relative "$file"):$line uses $description ($needle) without '$guard_spec'"
      fi
    done < <(swift_files | run_on_files grep -nF -- "$needle" 2>/dev/null || true)
  done
}

scan_scene_lifecycle() {
  if ! source_files | run_on_files grep -lF -- "UIApplicationSceneManifest" 2>/dev/null | grep -q .; then
    fail "missing UIApplicationSceneManifest in Info.plist or project.yml (scene lifecycle required)"
  fi
  if ! swift_files | run_on_files grep -lE '(@main\b|UIApplicationSceneDelegate)' 2>/dev/null | grep -q .; then
    fail "no @main scene entry point found for the SwiftUI App lifecycle"
  fi
}

run_audit() {
  VIOLATIONS=()
  FAILURES=0

  scan_banned "@Observable" "@Observable macro"
  scan_banned "SwiftData" "SwiftData"
  scan_banned "ClockKit" "ClockKit"
  scan_banned "NSOrderedSet" "NSOrderedSet"
  scan_banned "ContentUnavailableView" "ContentUnavailableView (iOS 17+)"
  scan_banned "TipKit" "TipKit (iOS 17+)"
  scan_banned "systemUptime" "systemUptime (sleep-pausing clock)"
  scan_banned_swift "import Observation" "Observation module"
  scan_banned_swift "import SwiftData" "SwiftData module"
  scan_banned_swift "import ClockKit" "ClockKit module"

  scan_banned_pattern '\.onChange\(of:[^)]*\)[[:space:]]*\{[[:space:]]*[A-Za-z_][A-Za-z0-9_]*,[[:space:]]*[A-Za-z_][A-Za-z0-9_]*[[:space:]]+in' \
    "two-parameter .onChange(of:) closure (iOS 17 signature)"

  scan_core_purity

  scan_platform_guards
  scan_available_guards "Activity.request" "if #available(iOS 16.1" -- "Activity.request"
  scan_available_guards "MKMapConfiguration" "if #available(iOS 17.0" -- "MKMapConfiguration"
  scan_available_guards "AppIntent" "if #available(iOS 17.0|@available(iOS 17.0" -- ": AppIntent"

  scan_scene_lifecycle
}

report() {
  if [ "${#VIOLATIONS[@]}" -gt 0 ]; then
    printf '%s\n' "${VIOLATIONS[@]}"
  fi
}

self_test() {
  local tmp
  tmp="$(mktemp -d)"
  local status=0

  build_clean_tree() {
    mkdir -p "$tmp/clean/App" "$tmp/clean/Packages/AviationCore/Sources/AviationCore"
    cat > "$tmp/clean/project.yml" <<'YAML'
name: JetBatu
settings:
  base:
    INFOPLIST_KEY_UIApplicationSceneManifest_Generation: YES
YAML
    cat > "$tmp/clean/App/JetBatuApp.swift" <<'SWIFT'
import SwiftUI

@main
struct JetBatuApp: App {
    var body: some Scene {
        WindowGroup {
            Text("JetBatu")
        }
    }
}
SWIFT
    cat > "$tmp/clean/App/CockpitScene.swift" <<'SWIFT'
import SwiftUI

#if os(iOS)
func keepAwake() {
    UIApplication.shared.isIdleTimerDisabled = true
    let feedback = UIImpactFeedbackGenerator(style: .soft)
    feedback.prepare()
}
#endif

func refreshIfNeeded(_ value: Int) {
    Text("x").onChange(of: value) { newValue in
        _ = newValue
    }
}
SWIFT
    cat > "$tmp/clean/App/MacScene.swift" <<'SWIFT'
import SwiftUI

#if os(macOS)
func macPresence() -> MenuBarExtra<Text, Text> {
    MenuBarExtra("JetBatu") {
        Text("Focus")
    }
}
#endif
SWIFT
    cat > "$tmp/clean/App/FocusIntent.swift" <<'SWIFT'
import AppIntents

@available(iOS 17.0, macOS 14.0, *)
struct CleanFocusIntent: AppIntent {
    static var title: LocalizedStringResource { "Focus" }

    func perform() async throws -> some IntentResult {
        .result()
    }
}
SWIFT
    cat > "$tmp/clean/Packages/AviationCore/Sources/AviationCore/Timer.swift" <<'SWIFT'
import Foundation

public func elapsed(using clock: ContinuousClock) -> Duration {
    clock.now.duration(to: clock.now)
}
SWIFT
  }

  build_clean_tree
  if bash "${BASH_SOURCE[0]}" --root "$tmp/clean" > "$tmp/clean.log" 2>&1; then
    echo "  ok   clean tree passes"
  else
    echo "  FAIL clean tree was rejected:"
    sed 's/^/       /' "$tmp/clean.log"
    status=1
  fi

  run_case() {
    local label="$1"
    local mutation="$2"
    rm -rf "$tmp/case"
    cp -r "$tmp/clean" "$tmp/case"
    eval "$mutation"
    if bash "${BASH_SOURCE[0]}" --root "$tmp/case" > "$tmp/case.log" 2>&1; then
      echo "  FAIL $label was not detected"
      status=1
    else
      echo "  ok   $label detected"
    fi
  }

  run_case "systemUptime usage" \
    'printf "\nlet up = ProcessInfo.processInfo.systemUptime\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "@Observable macro" \
    'printf "\n@Observable final class Store {}\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "SwiftData import" \
    'printf "\nimport SwiftData\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "CoreLocation inside AviationCore" \
    'printf "\nimport CoreLocation\n" >> "$tmp/case/Packages/AviationCore/Sources/AviationCore/Timer.swift"'
  run_case "SwiftUI inside AviationCore" \
    'printf "\nimport SwiftUI\n" >> "$tmp/case/Packages/AviationCore/Sources/AviationCore/Timer.swift"'
  run_case "unguarded UIApplication after #endif" \
    'printf "\nfunc rogue() { _ = UIApplication.shared }\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "UIApplication in the #else branch" \
    'printf "\n#if os(macOS)\nfunc mac() {}\n#else\nfunc rogue() { _ = UIApplication.shared }\n#endif\n" >> "$tmp/case/App/MacScene.swift"'
  run_case "unguarded NSApplication" \
    'printf "\nfunc rogue() { _ = NSApplication.shared }\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "unguarded MenuBarExtra" \
    'printf "\nfunc rogue() -> MenuBarExtra<Text, Text>? { nil }\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "two-parameter onChange" \
    'printf "\nfunc legacy() { Text(\"x\").onChange(of: 1) { oldValue, newValue in _ = oldValue; _ = newValue } }\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "missing scene manifest" \
    'grep -v "UIApplicationSceneManifest" "$tmp/case/project.yml" > "$tmp/case/project.yml.scene" && mv "$tmp/case/project.yml.scene" "$tmp/case/project.yml"'
  run_case "AppIntent without any availability guard" \
    'printf "\nstruct RogueIntent: AppIntent {}\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "ContentUnavailableView" \
    'printf "\nfunc newer() { ContentUnavailableView(\"Empty\", systemImage: \"x\") }\n" >> "$tmp/case/App/CockpitScene.swift"'

  rm -rf "$tmp"
  if [ "$status" -eq 0 ]; then
    echo "audit_legacy_apis.sh --self-test: PASS"
  else
    echo "audit_legacy_apis.sh --self-test: FAIL"
  fi
  return "$status"
}

main() {
  local self_test_requested=0
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --root)
        ROOT="$(cd "$2" && pwd)"
        shift 2
        ;;
      --self-test)
        self_test_requested=1
        shift
        ;;
      *)
        echo "unknown argument: $1" >&2
        return 2
        ;;
    esac
  done

  if [ "$self_test_requested" -eq 1 ]; then
    self_test
    return $?
  fi

  run_audit
  if [ "$FAILURES" -gt 0 ]; then
    echo "audit_legacy_apis.sh: FAIL ($FAILURES violations)"
    report
    return 1
  fi
  echo "audit_legacy_apis.sh: PASS (no banned or unguarded legacy-risk APIs)"
  return 0
}

main "$@"
