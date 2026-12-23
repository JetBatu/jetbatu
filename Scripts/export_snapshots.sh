#!/usr/bin/env bash
set -euo pipefail

platform="${1:-ios}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
destination="${repo_root}/.artifacts"
bundle_id="${JETBATU_BUNDLE_ID:-com.jetbatu.app}"

mkdir -p "${destination}"

pick_latest() {
    local best="" best_stamp=0 candidate stamp
    for candidate in "$@"; do
        [ -d "${candidate}" ] || continue
        stamp=$(stat -f %m "${candidate}" 2>/dev/null || echo 0)
        if [ "${stamp}" -ge "${best_stamp}" ]; then
            best="${candidate}"
            best_stamp="${stamp}"
        fi
    done
    printf '%s' "${best}"
}

candidates=()
if [ "${platform}" = "ios" ]; then
    container=$(xcrun simctl get_app_container booted "${bundle_id}" data 2>/dev/null || true)
    if [ -n "${container}" ]; then
        candidates+=("${container}/tmp/JetBatuArtifacts")
    fi
    shopt -s nullglob
    for directory in "${HOME}"/Library/Developer/CoreSimulator/Devices/*/data/Containers/Data/Application/*/tmp/JetBatuArtifacts; do
        candidates+=("${directory}")
    done
    shopt -u nullglob
else
    tmp_root="${TMPDIR:-/tmp}"
    while IFS= read -r directory; do
        candidates+=("${directory}")
    done < <(find "${tmp_root}" -maxdepth 4 -type d -name JetBatuArtifacts 2>/dev/null || true)
fi

source_directory=""
if [ "${#candidates[@]}" -gt 0 ]; then
    source_directory=$(pick_latest "${candidates[@]}")
fi
if [ -z "${source_directory}" ]; then
    echo "export_snapshots: no JetBatuArtifacts directory found for ${platform}" >&2
    exit 1
fi

echo "export_snapshots: copying ${source_directory} into ${destination}"
cp -R "${source_directory}/." "${destination}/"
rm -rf "${destination}/JetBatuArtifacts"

shopt -s nullglob
snapshots=("${destination}"/g8-snapshots/*.png)
reports=("${destination}"/g7-accessibility.json "${destination}"/g8-snapshots.json "${destination}"/g8-viewthatfits.json "${destination}"/g8-macos-layout.json "${destination}"/g13-perf.json "${destination}"/g14-failure-matrix.json)
shopt -u nullglob

echo "export_snapshots: ${#snapshots[@]} snapshot PNGs"
present=0
for report in "${reports[@]}"; do
    if [ -f "${report}" ]; then
        present=$((present + 1))
        echo "export_snapshots: $(basename "${report}")"
    fi
done
echo "export_snapshots: ${present}/${#reports[@]} evidence reports present"

if [ "${#snapshots[@]}" -eq 0 ] && [ "${present}" -eq 0 ]; then
    echo "export_snapshots: nothing was exported" >&2
    exit 1
fi
