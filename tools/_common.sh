#!/usr/bin/env bash
# Shared helpers for the scripts in tools/. Source it; don't run it.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_VERSION="$(tr -d '[:space:]' < "$REPO_ROOT/.godot-version")"
GODOT_CACHE_DIR="${GODOT_CACHE_DIR:-$HOME/.cache/godot}"

# Directories that are not project code (vendored, generated or output).
NON_PROJECT_DIRS=(addons .godot .git reports build android)

# build/ holds tool output (logs, reports, screenshots, exports). .gdignore keeps Godot from
# importing it as project content.
mkdir -p "$REPO_ROOT/build" && touch "$REPO_ROOT/build/.gdignore"

if [[ -t 1 ]]; then
  C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'; C_BOLD=$'\e[1m'; C_RESET=$'\e[0m'
else
  C_RED=""; C_GREEN=""; C_YELLOW=""; C_BOLD=""; C_RESET=""
fi

log_step() { echo "${C_BOLD}==> $*${C_RESET}"; }
log_ok() { echo "${C_GREEN}OK${C_RESET} $*"; }
log_warn() { echo "${C_YELLOW}WARN${C_RESET} $*" >&2; }
log_fail() { echo "${C_RED}FAIL${C_RESET} $*" >&2; }

# Path of the cached Godot binary for the pinned version (may not exist yet).
cached_godot_path() {
  case "$(uname -s)" in
    Darwin) echo "$GODOT_CACHE_DIR/$GODOT_VERSION/Godot.app/Contents/MacOS/Godot" ;;
    *) echo "$GODOT_CACHE_DIR/$GODOT_VERSION/godot" ;;
  esac
}

# Prints the Godot binary to use: $GODOT, then the cached pinned version, then `godot` on PATH.
# Returns 1 if none is found.
resolve_godot() {
  local candidate
  if [[ -n "${GODOT:-}" ]]; then
    candidate="$GODOT"
  elif [[ -x "$(cached_godot_path)" ]]; then
    candidate="$(cached_godot_path)"
  elif command -v godot > /dev/null 2>&1; then
    candidate="$(command -v godot)"
  else
    return 1
  fi
  local want="${GODOT_VERSION/-/.}" have
  have="$("$candidate" --version 2> /dev/null | head -n 1)"
  if [[ "$have" != "$want"* ]]; then
    log_warn "Godot version mismatch: using '$have', project pins '$GODOT_VERSION' (.godot-version)."
  fi
  echo "$candidate"
}

require_godot() {
  if ! GODOT_BIN="$(resolve_godot)"; then
    log_fail "Godot not found. Run tools/install_godot.sh or set GODOT=/path/to/godot."
    exit 1
  fi
  export GODOT_BIN
}

# Lists project GDScript files (vendored and generated directories excluded), NUL-separated.
project_gd_files() {
  local prune=()
  for d in "${NON_PROJECT_DIRS[@]}"; do prune+=(-path "./$d" -prune -o); done
  (cd "$REPO_ROOT" && find . "${prune[@]}" -name '*.gd' -print0)
}

# Runs a command with a time limit when `timeout`/`gtimeout` is available (Godot can hang on
# some script errors; a limit keeps hooks and CI from blocking forever).
with_timeout() {
  local secs="$1"
  shift
  if command -v timeout > /dev/null 2>&1; then
    timeout "$secs" "$@"
  elif command -v gtimeout > /dev/null 2>&1; then
    gtimeout "$secs" "$@"
  else
    "$@"
  fi
}

# Imports the project (`godot --import`) and writes the log to $1. Returns non-zero if the import
# reports errors. On a fresh checkout (no .godot/) the first pass reports errors for files that
# the import itself generates (translations listed in project.godot, the font the custom theme
# uses), because Godot loads them at startup before importing. A second pass must be clean.
godot_import() {
  local log="$1" pass
  for pass in 1 2; do
    if with_timeout 300 "$GODOT_BIN" --headless --path . --import > "$log" 2>&1 \
      && ! grep -qE 'SCRIPT ERROR|Parse Error|^ERROR:' "$log"; then
      return 0
    fi
    [[ "$pass" == 2 ]] || log_warn "first import reported errors (normal on a fresh checkout), importing again"
  done
  return 1
}

# Prints a Godot log without the version header and blank lines.
strip_godot_header() {
  grep -v -e '^Godot Engine v' -e '^[[:space:]]*$' || true
}

# Reads a Godot log (run with --verbose) on stdin and prints the lines that are problems: script
# and parse errors, ERROR and WARNING lines and leaked instances.
# Known engine issue, tolerated: Godot 4.8 leaks one internal ResourceLoader token (a RefCounted
# with reference count 0) per resource that a threaded load pulls in through `preload`. It is
# freed memory-wise never, but bounded and harmless, so the summary warning and these exact
# leak lines are skipped. Any other leaked instance is reported.
godot_log_problems() {
  awk '
    /^Leaked instance: RefCounted:[0-9]+ - Reference count: 0$/ { next }
    /^WARNING: [0-9]+ ObjectDB instances? (was|were) leaked at exit/ { skip_at = 1; next }
    skip_at && /^ +at: / { skip_at = 0; next }
    { skip_at = 0 }
    /SCRIPT ERROR|Parse Error|^ERROR:|^WARNING:|^Leaked instance:/ { print }
  '
}
