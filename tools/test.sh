#!/usr/bin/env bash
# Runs gdUnit4 test suites headlessly and writes JUnit/HTML reports to build/reports/tests.
#
# Usage: tools/test.sh [res://path ...]   (default: res://tests)
set -euo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
require_godot
cd "$REPO_ROOT"

paths=("$@")
[[ ${#paths[@]} -eq 0 ]] && paths=("res://tests")
args=()
for p in "${paths[@]}"; do args+=(-a "$p"); done

# Make sure the global class cache is current (new class_name scripts).
with_timeout 300 "$GODOT_BIN" --headless --path . --import > /dev/null 2>&1 || true

# --ignoreHeadlessMode: our suites don't rely on real input events. Tests that need them must run
# with a display (e.g. xvfb-run) instead of --headless.
# gdUnit exit codes: 0 = passed; anything else (failures, errors, orphan nodes) fails the run.
GODOT_BIN="$GODOT_BIN" with_timeout 600 addons/gdUnit4/runtest.sh --headless --ignoreHeadlessMode \
  -rd build/reports/tests -rc 1 "${args[@]}"
