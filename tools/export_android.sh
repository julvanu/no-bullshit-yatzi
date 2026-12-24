#!/usr/bin/env bash
# Exports the game for Android.
#
#   tools/export_android.sh            debug APK  (preset "Android APK")  -> build/android/game-debug.apk
#   tools/export_android.sh --release  release AAB (preset "Android Play", Gradle) -> build/android/game-release.aab
#   tools/export_android.sh --release-apk  signed release APK (preset "Android APK") for sideloading
#                                      and self-updates -> build/android/game-release.apk (ADR 0005)
#
# Needs:
#   - export templates: installed automatically (tools/install_export_templates.sh)
#   - Android SDK with platform-tools, build-tools/36.1.0, platforms/android-36 and
#     cmdline-tools/latest. Godot reads its path from the editor setting
#     export/android/android_sdk_path, which defaults to $ANDROID_HOME on first start.
#   - JDK 17 (editor setting export/android/java_sdk_path, default $JAVA_HOME)
#   - release and release-apk: GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD
#     (debug builds use Godot's debug keystore or GODOT_ANDROID_KEYSTORE_DEBUG_*)
set -euo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

mode="debug"
for arg in "$@"; do
  case "$arg" in
    --release) mode="release" ;;
    --release-apk) mode="release-apk" ;;
    -h | --help)
      sed -n '2,16p' "$0"
      exit 0
      ;;
    *)
      log_fail "Unknown argument: $arg"
      exit 1
      ;;
  esac
done

require_godot
cd "$REPO_ROOT" || exit 1
"$REPO_ROOT/tools/install_export_templates.sh" > /dev/null

editor_settings="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-${GODOT_VERSION%%-*}.tres"
if [[ -n "${ANDROID_HOME:-}" && -f "$editor_settings" ]] \
  && ! grep -qF "export/android/android_sdk_path = \"$ANDROID_HOME\"" "$editor_settings"; then
  log_warn "ANDROID_HOME differs from Godot's editor setting export/android/android_sdk_path"
  log_warn "($editor_settings). Godot uses the editor setting; change it there if the export fails."
fi

if [[ "$mode" != "debug" ]]; then
  for var in GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER \
    GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; do
    if [[ -z "${!var:-}" ]]; then
      log_fail "$var is not set. See docs/RELEASE.md."
      exit 1
    fi
  done
fi
if [[ "$mode" == "release" ]]; then
  preset="Android Play"
  output="build/android/game-release.aab"
  export_args=(--export-release "$preset" "$REPO_ROOT/$output")
  # The Gradle build needs the Android build template in android/build (not committed).
  [[ -f android/build/build.gradle ]] || export_args=(--install-android-build-template "${export_args[@]}")
elif [[ "$mode" == "release-apk" ]]; then
  preset="Android APK"
  output="build/android/game-release.apk"
  export_args=(--export-release "$preset" "$REPO_ROOT/$output")
else
  preset="Android APK"
  output="build/android/game-debug.apk"
  export_args=(--export-debug "$preset" "$REPO_ROOT/$output")
fi

mkdir -p build/android build/logs
rm -f "$output"
# Import first: exporting an unimported project (fresh checkout, CI) logs errors for resources
# that Godot loads at startup before the export's own import has created them.
import_log="build/logs/export_android_import.log"
log_step "Importing project"
if ! godot_import "$import_log"; then
  grep -E -A1 'SCRIPT ERROR|Parse Error|^ERROR:' "$import_log" | head -40
  log_fail "Import failed (log: $import_log)"
  exit 1
fi
log="build/logs/export_android_${mode}.log"
log_step "Exporting '$preset' -> $output"
with_timeout 1800 "$GODOT_BIN" --headless --path . "${export_args[@]}" > "$log" 2>&1 || true
problems="$(grep -E -A1 'SCRIPT ERROR|Parse Error|^ERROR:' "$log" || true)"
if [[ ! -s "$output" || -n "$problems" ]]; then
  if [[ -n "$problems" ]]; then
    head -40 <<< "$problems"
  else
    strip_godot_header < "$log" | tail -40
  fi
  log_fail "Export failed (log: $log)"
  exit 1
fi
if grep -q "WARNING:" "$log"; then
  grep -A1 "WARNING:" "$log" | head -20
fi

if [[ "$output" == *.apk ]]; then
  python3 -I "$REPO_ROOT/tools/verify_android_package.py" "$REPO_ROOT/$output"
fi
log_ok "$output ($(du -h "$output" | cut -f1))"
