#!/usr/bin/env bash
# Runs the app with a real renderer and saves screenshots, e.g. to check UI changes visually.
# Uses a virtual display (xvfb-run) when available, so it also works on servers and in CI.
# The capture script is attached through a temporary override.cfg; the project stays unchanged.
#
# Usage: tools/screenshot.sh [--scene res://path.tscn] [--times 0.5,2] [--size 540x960]
#                            [--out build/screenshots]
# Default: normal app start (boot flow), screenshots at 0.5 s and 2 s, 540x960 (portrait).
# Note: renders with the Compatibility (OpenGL) renderer; on devices the Mobile renderer
# looks the same for UI, but 3D lighting/effects can differ.
set -euo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

scene=""
times="0.5,2"
size="540x960"
out="build/screenshots"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --scene) scene="$2"; shift 2 ;;
    --times) times="$2"; shift 2 ;;
    --size) size="$2"; shift 2 ;;
    --out) out="$2"; shift 2 ;;
    -h | --help) sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) log_fail "Unknown option: $1"; exit 2 ;;
  esac
done

require_godot
cd "$REPO_ROOT"
override="$REPO_ROOT/override.cfg"
if [[ -e "$override" ]]; then
  log_fail "override.cfg already exists; remove it first."
  exit 1
fi
trap 'rm -f "$override"' EXIT
printf '[autoload]\n\nScreenshotCapture="*res://tools/screenshot_capture.gd"\n' > "$override"

mkdir -p "$out"
rm -f "$out"/shot_*.png
args=(--path . --rendering-driver opengl3 --audio-driver Dummy --resolution "$size")
[[ -n "$scene" ]] && args+=(--scene "$scene")
runner=()
command -v xvfb-run > /dev/null 2>&1 && runner=(xvfb-run -a -s "-screen 0 1920x1920x24")

SHOT_DIR="$(cd "$out" && pwd)" SHOT_TIMES="$times" \
  with_timeout 120 "${runner[@]}" "$GODOT_BIN" "${args[@]}" 2>&1 | grep -E 'SCREENSHOT|SCRIPT ERROR|^ERROR' || true
ls "$out"/shot_*.png > /dev/null 2>&1 || { log_fail "no screenshots written"; exit 1; }
