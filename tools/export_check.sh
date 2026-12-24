#!/usr/bin/env bash
# Checks that the exported game contains the scenes and resources as the project has them: exports
# the game's files (a .pck, no export templates needed) and compares every stored property of
# every scene node and resource with the project. Catches what the export loses or changes, for
# example Godot 4.8 dropping a scene's PackedStringArray properties (the settings dropdowns then
# showed no choices on the phone, while every test of the project passed).
#
# Usage: tools/export_check.sh [preset]   (default: "Android APK")
set -euo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
require_godot
cd "$REPO_ROOT"

preset="${1:-Android APK}"
out="build/export_check"
rm -rf "$out"
mkdir -p "$out"
checker="$REPO_ROOT/tools/export_check.gd"

if ! with_timeout 600 "$GODOT_BIN" --headless --path . --export-pack "$preset" "$out/game.pck" \
  > "$out/export.log" 2>&1 || [[ ! -s "$out/game.pck" ]]; then
  grep -E 'ERROR|error' "$out/export.log" | head -20 || true
  log_fail "export of '$preset' failed (log: $out/export.log)"
  exit 1
fi

run_checker() {
  local log="$1"
  shift
  if ! with_timeout 300 "$GODOT_BIN" --headless "$@" > "$log" 2>&1 \
    || grep -qE 'SCRIPT ERROR|Parse Error' "$log"; then
    strip_godot_header < "$log" | head -20
    log_fail "export check script failed (log: $log)"
    exit 1
  fi
}

run_checker "$out/list.log" --path . -s "$checker" -- list "$REPO_ROOT/$out/files.txt"
run_checker "$out/project.log" --path . -s "$checker" \
  -- dump "$REPO_ROOT/$out/files.txt" "$REPO_ROOT/$out/project.txt"
run_checker "$out/exported.log" --main-pack "$out/game.pck" -s "$checker" \
  -- dump "$REPO_ROOT/$out/files.txt" "$REPO_ROOT/$out/exported.txt"

files="$(wc -l < "$out/files.txt" | tr -d ' ')"
if diff -u "$out/project.txt" "$out/exported.txt" > "$out/diff.txt"; then
  log_ok "export check: $files scenes and resources exported unchanged"
else
  head -40 "$out/diff.txt"
  log_fail "export check: the exported game differs from the project ('-' project, '+' export; $out/diff.txt)"
  exit 1
fi
