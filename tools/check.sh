#!/usr/bin/env bash
# Runs every quality gate: format, lint, import + parse check, smoke run, export check, tests.
# Identical locally, in the Claude Code hook setup and in CI. Run it before every commit.
#
# Usage: tools/check.sh [--fix] [--fast]
#   --fix   apply gdformat instead of only checking the formatting
#   --fast  skip the test suites
set -uo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

fix=0
fast=0
for arg in "$@"; do
  case "$arg" in
    --fix) fix=1 ;;
    --fast) fast=1 ;;
    -h | --help)
      sed -n '2,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      log_fail "Unknown option: $arg"
      exit 2
      ;;
  esac
done

cd "$REPO_ROOT" || exit 1
failed=()
mapfile -d '' gd_files < <(project_gd_files)
log_dir="build/logs"
mkdir -p "$log_dir"

log_step "1/4 Format (gdformat)"
if ! command -v gdformat > /dev/null 2>&1; then
  log_fail "gdtoolkit not installed: pip install -r requirements-dev.txt"
  failed+=("format")
elif [[ $fix -eq 1 ]]; then
  gdformat "${gd_files[@]}" || failed+=("format")
else
  if gdformat --check "${gd_files[@]}"; then
    log_ok "formatting"
  else
    log_fail "formatting (fix with: tools/check.sh --fix)"
    failed+=("format")
  fi
fi

log_step "2/4 Lint (gdlint, shellcheck)"
if ! command -v gdlint > /dev/null 2>&1; then
  log_fail "gdtoolkit not installed: pip install -r requirements-dev.txt"
  failed+=("lint")
elif gdlint "${gd_files[@]}"; then
  log_ok "lint"
else
  failed+=("lint")
fi
if command -v shellcheck > /dev/null 2>&1; then
  if shellcheck -x tools/*.sh; then
    log_ok "shellcheck"
  else
    failed+=("shellcheck")
  fi
else
  log_warn "shellcheck not installed, shell scripts not linted (pip install -r requirements-dev.txt)"
fi

log_step "3/4 Import, parse check, smoke run, export check (Godot)"
require_godot
if ! godot_import "$log_dir/import.log"; then
  strip_godot_header < "$log_dir/import.log"
  log_fail "import"
  failed+=("import")
fi
if with_timeout 300 "$GODOT_BIN" --headless --path . --scene res://tools/parse_check.tscn \
  > "$log_dir/parse_check.log" 2>&1 \
  && ! grep -qE 'SCRIPT ERROR|Parse Error' "$log_dir/parse_check.log"; then
  log_ok "$(grep '^parse_check:' "$log_dir/parse_check.log")"
else
  strip_godot_header < "$log_dir/parse_check.log"
  log_fail "parse check"
  failed+=("parse")
fi

# Smoke run: start the real app (all autoloads, boot flow) and require that it reaches the
# main menu without errors or warnings.
smoke_marker="Scene changed: main_menu"
smoke_ok=0
if with_timeout 120 "$GODOT_BIN" --headless --path . --verbose --quit-after 300 \
  > "$log_dir/smoke.log" 2>&1 && grep -q "$smoke_marker" "$log_dir/smoke.log"; then
  smoke_ok=1
fi
smoke_problems="$(godot_log_problems < "$log_dir/smoke.log")"
if [[ $smoke_ok -eq 1 && -z "$smoke_problems" ]]; then
  log_ok "smoke run reached the main menu"
else
  echo "$smoke_problems" | head -40
  log_fail "smoke run (expected '$smoke_marker' and no errors; log: $log_dir/smoke.log)"
  failed+=("smoke")
fi

# Export check: the exported game must contain the scenes and resources as the project has them
# (the tests only see the project).
if tools/export_check.sh > "$log_dir/export_check.log" 2>&1; then
  grep '^OK' "$log_dir/export_check.log" | sed 's/^OK //' | while read -r line; do log_ok "$line"; done
else
  cat "$log_dir/export_check.log"
  failed+=("export")
fi

log_step "4/4 Tests (gdUnit4)"
if [[ $fast -eq 1 ]]; then
  log_warn "skipped (--fast)"
elif tools/test.sh > "$log_dir/tests.log" 2>&1; then
  summary="$(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$log_dir/tests.log")"
  log_ok "$(grep -m1 '^Overall Summary' <<< "$summary" || echo tests)"
else
  # Show each failed test with its report block, then the summary.
  sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$log_dir/tests.log" \
    | awk '/ > .* (FAILED|ERROR)/ {p = 1} p {print} /^$/ {p = 0} /^Overall Summary|Abnormal exit/ {print}' \
    | head -80
  log_fail "tests (full log: $log_dir/tests.log, reports: build/reports/tests)"
  failed+=("tests")
fi

echo
if [[ ${#failed[@]} -gt 0 ]]; then
  log_fail "check failed: ${failed[*]}"
  exit 1
fi
log_ok "all checks passed"
