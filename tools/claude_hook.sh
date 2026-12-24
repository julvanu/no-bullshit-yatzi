#!/usr/bin/env bash
# Claude Code PostToolUse hook: after an edit to a project .gd file, auto-format it, lint it and
# parse-check it with Godot. Exit code 2 sends the problems back to Claude so it fixes them.
# Missing tools are reported once but never block editing.
set -uo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

input="$(cat)"
if command -v jq > /dev/null 2>&1; then
  file="$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2> /dev/null)"
else
  file="$(printf '%s' "$input" | python3 -c \
    'import json, sys; print(json.load(sys.stdin).get("tool_input", {}).get("file_path", ""))' \
    2> /dev/null)"
fi

[[ "$file" == *.gd && -f "$file" ]] || exit 0
case "$file" in
  "$REPO_ROOT"/*) rel="${file#"$REPO_ROOT"/}" ;;
  *) exit 0 ;;
esac
for d in "${NON_PROJECT_DIRS[@]}"; do
  [[ "$rel" == "$d"/* ]] && exit 0
done

problems=""

if command -v gdformat > /dev/null 2>&1; then
  if ! out="$(gdformat "$file" 2>&1)"; then
    problems+="gdformat could not parse the file:"$'\n'"$out"$'\n'
  fi
  if command -v gdlint > /dev/null 2>&1 && ! out="$(gdlint "$file" 2>&1)"; then
    problems+="gdlint:"$'\n'"$out"$'\n'
  fi
else
  echo "claude_hook: gdtoolkit not installed (pip install -r requirements-dev.txt)" >&2
fi

godot_check() {
  with_timeout 60 "$GODOT_BIN" --headless --path "$REPO_ROOT" --check-only --script "res://$rel" 2>&1 \
    | grep -E -A2 'SCRIPT ERROR|Parse Error' | grep -v '^--$'
}

if GODOT_BIN="$(resolve_godot 2> /dev/null)"; then
  errors="$(godot_check)"
  # A new or renamed class_name is unknown until the class cache is refreshed: import, retry.
  if grep -qE 'Could not find type|not declared in the current scope|Could not resolve' <<< "$errors"; then
    with_timeout 300 "$GODOT_BIN" --headless --path "$REPO_ROOT" --import > /dev/null 2>&1
    errors="$(godot_check)"
  fi
  [[ -n "$errors" ]] && problems+="Godot parse check:"$'\n'"$errors"$'\n'
else
  echo "claude_hook: Godot not found, parse check skipped (tools/install_godot.sh)" >&2
fi

if [[ -n "$problems" ]]; then
  printf 'Checks failed for %s:\n%s' "$rel" "$problems" >&2
  exit 2
fi
exit 0
