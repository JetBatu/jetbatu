#!/usr/bin/env bash
# Xcode Cloud post-clone hook. Runs on the CI machine after checkout, before the first build.
# Kept network-free and idempotent: it only inspects the toolchain and verifies the checked-in data.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

echo "== JetBatu post-clone =="

echo "-- toolchain --"
xcodebuild -version || true
swift --version || true
python3 --version || true

if command -v xcodegen >/dev/null 2>&1; then
  echo "-- xcodegen $("$(command -v xcodegen)" --version 2>/dev/null || echo unknown) --"
  xcodegen generate
else
  echo "-- xcodegen not installed on this runner; the project must be generated elsewhere --"
fi

echo "-- dataset integrity --"
python3 Scripts/validate_airports.py

echo "-- auditor self-tests --"
bash Scripts/audit_legacy_apis.sh --self-test
bash Scripts/audit_placeholders.sh --self-test
python3 Scripts/validate_airports.py --self-test
python3 Scripts/generate_app_icons.py --self-test
python3 Scripts/build_airports_json.py --self-test
python3 Scripts/build_country_catalog.py --self-test
python3 Scripts/build_localization.py --self-test
python3 Scripts/audit_gates.py --self-test

echo "-- core package --"
swift test --package-path Packages/AviationCore

echo "== post-clone complete =="
