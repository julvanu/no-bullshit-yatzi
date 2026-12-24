#!/usr/bin/env bash
# Regenerates ui/theme/theme.tres (dark) and theme_light.tres from their design tokens
# (ui/theme/design_tokens.tres and design_tokens_light.tres).
set -euo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
require_godot
cd "$REPO_ROOT" || exit 1

for tokens in ui/theme/design_tokens.tres ui/theme/design_tokens_light.tres; do
	if [[ ! -f "$tokens" ]]; then
		log_fail "$tokens is missing"
		exit 1
	fi
done
log_step "Importing project"
with_timeout 300 "$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
log_step "Building theme"
output="$(with_timeout 120 "$GODOT_BIN" --headless --path . --script res://tools/build_theme.gd 2>&1)"
if ! grep -q "BUILD_THEME_OK" <<<"$output" || grep -qE "SCRIPT ERROR|Parse Error|BUILD_THEME_FAIL" <<<"$output"; then
	echo "$output"
	log_fail "Theme build failed"
	exit 1
fi
log_ok "ui/theme/theme.tres and theme_light.tres written"
