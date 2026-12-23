#!/usr/bin/env bash
# JetBatu zero-placeholder audit (Gate G6).
#
#   bash Scripts/audit_placeholders.sh              audit the repository
#   bash Scripts/audit_placeholders.sh --root PATH  audit a different tree
#   bash Scripts/audit_placeholders.sh --self-test  prove the auditor fails on broken fixtures
#
# Scope: shipped code and content (Swift, Objective-C, plist, yml, HTML, .ckdb, JSON resources). Governance
# markdown, the audit tooling under Scripts/, and the generated airport dataset are out of scope because they
# legitimately name the markers being searched for.
#
# Exit code 0 means zero placeholders, zero unfinished markers, and zero empty SwiftUI bodies.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT="$DEFAULT_ROOT"
SELF="$SCRIPT_DIR/audit_placeholders.sh"
FAILURES=0
VIOLATIONS=()

MARKERS=(
  "TODO"
  "FIXME"
  "HACK"
  "XXX"
  "unimplemented"
  "not implemented"
  "Coming soon"
  "Lorem ipsum"
  "PLACEHOLDER"
  "placeholder-here"
)

fail() {
  VIOLATIONS+=("$1")
  FAILURES=$((FAILURES + 1))
}

relative() {
  printf '%s' "${1#"$ROOT"/}"
}

audited_files() {
  find "$ROOT" \
    \( -name .git -o -name .artifacts -o -name .build -o -name DerivedData -o -name .swiftpm \
       -o -name __pycache__ -o -name Scripts \) -prune -o \
    -type f \( -name '*.swift' -o -name '*.m' -o -name '*.h' -o -name '*.plist' -o -name '*.yml' \
       -o -name '*.yaml' -o -name '*.html' -o -name '*.xcstrings' -o -name '*.json' -o -name '*.ckdb' \) -print 2>/dev/null \
    | grep -vF -- "$SELF" \
    | grep -vE '/(airports\.json|Contents\.json)$' \
    | sort
}

swift_files() {
  audited_files | grep -E '\.swift$' || true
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

# WidgetKit requires a method literally named `placeholder(in:)`; the required Apple API name is the only
# exemption, and the self-test proves a genuine placeholder in the same file is still reported.
ALLOWED_API_LINES='func[[:space:]]+placeholder\(in[[:space:]]+context:[[:space:]]+Context\)'

scan_markers() {
  local marker="$1"
  local escaped
  escaped="$(printf '%s' "$marker" | sed 's/[][\.^$*+?(){}|/]/\\&/g')"
  local pattern="(^|[^[:alnum:]_])${escaped}([^[:alnum:]_]|$)"
  local file line text
  while IFS=: read -r file line text; do
    [ -z "${file:-}" ] && continue
    if printf '%s' "${text:-}" | grep -qE -- "$ALLOWED_API_LINES"; then
      continue
    fi
    fail "$(relative "$file"):$line contains placeholder marker '$marker'"
  done < <(audited_files | run_on_files grep -nE -i -- "$pattern" 2>/dev/null || true)
}

scan_empty_bodies() {
  local file line
  while IFS=: read -r file line _; do
    [ -z "${file:-}" ] && continue
    fail "$(relative "$file"):$line has an empty View body"
  done < <(
    swift_files | run_on_files awk '
      /var[[:space:]]+body[[:space:]]*:[[:space:]]*some[[:space:]]+View[[:space:]]*\{[[:space:]]*\}/ {
        print FILENAME ":" FNR ":empty"
        next
      }
      /var[[:space:]]+body[[:space:]]*:[[:space:]]*some[[:space:]]+View[[:space:]]*\{[[:space:]]*$/ {
        here = FNR
        if ((getline nxt) > 0) {
          if (nxt ~ /^[[:space:]]*\}[[:space:]]*$/) {
            print FILENAME ":" here ":empty"
          }
        }
      }
    ' 2>/dev/null || true
  )
}

scan_stub_returns() {
  local file line
  while IFS=: read -r file line _; do
    [ -z "${file:-}" ] && continue
    fail "$(relative "$file"):$line returns a stub EmptyView body"
  done < <(
    swift_files | run_on_files grep -nE 'body[[:space:]]*:[[:space:]]*some[[:space:]]+View[[:space:]]*\{[[:space:]]*EmptyView\(\)[[:space:]]*\}' 2>/dev/null || true
  )
}

run_audit() {
  VIOLATIONS=()
  FAILURES=0

  local marker
  for marker in "${MARKERS[@]}"; do
    scan_markers "$marker"
  done
  scan_empty_bodies
  scan_stub_returns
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

  mkdir -p "$tmp/clean/App" "$tmp/clean/Docs/legal"
  cat > "$tmp/clean/App/View.swift" <<'SWIFT'
import SwiftUI

struct CockpitView: View {
    let remaining: String

    var body: some View {
        VStack {
            Text(remaining)
        }
    }
}

struct EmptyStateView: View {
    var body: some View {
        Text("No flights logged yet")
    }
}
SWIFT
  cat > "$tmp/clean/Docs/legal/privacy.html" <<'HTML'
<!doctype html>
<html lang="en"><head><title>Privacy</title></head><body><p>No tracking.</p></body></html>
HTML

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

  run_case "TODO marker" 'printf "\n// TODO: wire the cockpit\n" >> "$tmp/case/App/View.swift"'
  run_case "FIXME marker" 'printf "\n// FIXME: landing animation\n" >> "$tmp/case/App/View.swift"'
  run_case "unimplemented marker" 'printf "\nfunc land() { fatalError(\"unimplemented\") }\n" >> "$tmp/case/App/View.swift"'
  run_case "XXX marker" 'printf "\n// XXX revisit\n" >> "$tmp/case/App/View.swift"'
  run_case "Lorem ipsum copy" 'printf "\n<p>Lorem ipsum dolor sit amet</p>\n" >> "$tmp/case/Docs/legal/privacy.html"'
  run_case "single-line empty body" \
    'printf "\nstruct Stub: View { var body: some View {} }\n" >> "$tmp/case/App/View.swift"'
  run_case "multi-line empty body" \
    'printf "\nstruct Stub2: View {\n    var body: some View {\n    }\n}\n" >> "$tmp/case/App/View.swift"'
  run_case "EmptyView stub body" \
    'printf "\nstruct Stub3: View { var body: some View { EmptyView() } }\n" >> "$tmp/case/App/View.swift"'
  run_case "marker beside the allowed WidgetKit API name" 'printf "\nfunc placeholder(in context: Context) -> Int { 0 }\n// TODO real work\n" >> "$tmp/case/App/CockpitScene.swift"'
  run_case "TODO inside HTML docs" 'printf "\n<!-- TODO: review with counsel -->\n" >> "$tmp/case/Docs/legal/privacy.html"'

  rm -rf "$tmp"
  if [ "$status" -eq 0 ]; then
    echo "audit_placeholders.sh --self-test: PASS"
  else
    echo "audit_placeholders.sh --self-test: FAIL"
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
    echo "audit_placeholders.sh: FAIL ($FAILURES violations)"
    report
    return 1
  fi
  echo "audit_placeholders.sh: PASS (no placeholders, no unfinished markers, no empty bodies)"
  return 0
}

main "$@"
