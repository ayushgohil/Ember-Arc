#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 || ! "$1" =~ ^(en|hi|gu)$ || ! "$2" =~ ^(welcome|home|create|insights|milestones|timer|widgets|themes)$ ]]; then
  echo "Usage: bash tool/capture_store_screenshot.sh {en|hi|gu} {welcome|home|create|insights|milestones|timer|widgets|themes}" >&2
  exit 2
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
output="$root/docs/screenshots/$1/$2.png"
mkdir -p "$(dirname "$output")"
if [[ -e "$output" ]]; then
  echo "Already exists: $output. Move the old capture before retrying." >&2
  exit 1
fi
temp="$(mktemp "${output}.XXXXXX")"
trap 'rm -f "$temp"' EXIT
adb exec-out screencap -p > "$temp"
# A PNG starts with this eight-byte signature. Guard against saving adb errors.
if [[ "$(od -An -tx1 -N8 "$temp" | tr -d ' \n')" != 89504e470d0a1a0a ]]; then
  echo "Capture did not produce a PNG." >&2
  exit 1
fi
mv "$temp" "$output"
printf 'Saved %s\n' "$output"
