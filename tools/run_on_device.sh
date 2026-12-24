#!/usr/bin/env bash
# Installs the debug APK on a connected Android device (USB or wireless debugging) and starts it.
#
#   tools/run_on_device.sh [--export] [--logcat] [path/to/app.apk]
#
#   --export   export the debug APK first (tools/export_android.sh)
#   --logcat   follow the game's log output after starting (Ctrl+C to stop)
#
# Needs adb (Android SDK platform-tools) on PATH or in $ANDROID_HOME/platform-tools.
set -euo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"
cd "$REPO_ROOT" || exit 1

apk="build/android/game-debug.apk"
do_export=0
logcat=0
for arg in "$@"; do
  case "$arg" in
    --export) do_export=1 ;;
    --logcat) logcat=1 ;;
    -h | --help)
      sed -n '2,10p' "$0"
      exit 0
      ;;
    *) apk="$arg" ;;
  esac
done

adb_bin="$(command -v adb || true)"
if [[ -z "$adb_bin" && -n "${ANDROID_HOME:-}" && -x "$ANDROID_HOME/platform-tools/adb" ]]; then
  adb_bin="$ANDROID_HOME/platform-tools/adb"
fi
if [[ -z "$adb_bin" ]]; then
  log_fail "adb not found. Install the Android SDK platform-tools or set ANDROID_HOME."
  exit 1
fi

if [[ $do_export -eq 1 ]]; then
  "$REPO_ROOT/tools/export_android.sh"
fi
if [[ ! -f "$apk" ]]; then
  log_fail "$apk not found. Run with --export or tools/export_android.sh first."
  exit 1
fi

devices="$("$adb_bin" devices | awk 'NR > 1 && $2 == "device" { print $1 }')"
if [[ -z "$devices" ]]; then
  log_fail "No device connected. Enable USB debugging (Developer options) and check 'adb devices'."
  exit 1
fi
if [[ "$(wc -l <<< "$devices")" -gt 1 && -z "${ANDROID_SERIAL:-}" ]]; then
  log_fail "Several devices connected; choose one with ANDROID_SERIAL=<serial>:"
  echo "$devices"
  exit 1
fi

package="$(sed -n 's/^package\/unique_name="\(.*\)"$/\1/p' export_presets.cfg | head -1)"
log_step "Installing $apk ($package)"
"$adb_bin" install -r "$apk"
log_step "Starting $package"
"$adb_bin" shell monkey -p "$package" -c android.intent.category.LAUNCHER 1 > /dev/null
log_ok "Started"
if [[ $logcat -eq 1 ]]; then
  pid="$("$adb_bin" shell pidof -s "$package" || true)"
  "$adb_bin" logcat ${pid:+--pid="$pid"} -v brief godot:V '*:S'
fi
