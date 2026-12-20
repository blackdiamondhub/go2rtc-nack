#!/usr/bin/env bash
# Apply patches/*.patch in order to the go2rtc checkout in the current directory.
# go2rtc v1.10.0 integrated patches 0001–0004 with upstream edits, so
# exact reverse application no longer identifies that stack on those releases.
# For older or unrecognized refs, keep the exact reverse-application check.
# A patch that neither applies nor is already upstream fails the build.
set -euo pipefail
dir=$(cd "$(dirname "$0")" && pwd)/patches
patches=("$dir"/*.patch)
n=${#patches[@]}

# Do patches 1..k all reverse-apply as a stack? Tried in the index only.
upstream_prefix() {
  local k=$1 i ok=0
  for ((i = k - 1; i >= 0; i--)); do
    git apply --cached -R "${patches[i]}" 2>/dev/null || { ok=1; break; }
  done
  git reset -q
  return $ok
}

tag=$(git describe --tags --exact-match HEAD 2>/dev/null || true)
skip=0
if [[ $tag =~ ^v1[.](0|[1-9][0-9]*)[.](0|[1-9][0-9]*)$ ]] &&
    (( BASH_REMATCH[1] >= 10 )); then
  # Skip only the specific patches known to have shipped upstream.
  for patch in "${patches[@]}"; do
    case "$(basename "$patch")" in
      000[1-4]-*) ((skip += 1)) ;;
      *) break ;;
    esac
  done
else
  for ((k = n; k > 0; k--)); do
    if upstream_prefix "$k"; then skip=$k; break; fi
  done
fi

for ((i = 0; i < n; i++)); do
  name=$(basename "${patches[i]}")
  if ((i < skip)); then
    echo "upstream $name (already applied, skipped)"
  elif git apply --index "${patches[i]}"; then
    echo "applied  $name"
  else
    echo "FAILED   $name does not apply to this release" >&2
    exit 1
  fi
done