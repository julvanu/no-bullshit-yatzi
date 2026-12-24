#!/usr/bin/env bash
# Downloads the Godot version pinned in .godot-version into $GODOT_CACHE_DIR
# (default ~/.cache/godot) and prints the binary path.
#
# Usage: tools/install_godot.sh
set -euo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

target="$(cached_godot_path)"
if [[ -x "$target" ]]; then
  echo "$target"
  exit 0
fi

case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) asset="Godot_v${GODOT_VERSION}_linux.x86_64" ;;
  Linux-aarch64 | Linux-arm64) asset="Godot_v${GODOT_VERSION}_linux.arm64" ;;
  Darwin-*) asset="Godot_v${GODOT_VERSION}_macos.universal" ;;
  *)
    log_fail "Unsupported platform $(uname -s)-$(uname -m). Install Godot $GODOT_VERSION manually and set GODOT."
    exit 1
    ;;
esac

url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/${asset}.zip"
dest="$GODOT_CACHE_DIR/$GODOT_VERSION"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "Downloading $url" >&2
curl -fsSL --retry 3 -o "$tmp/godot.zip" "$url"
mkdir -p "$dest"
unzip -q -o "$tmp/godot.zip" -d "$tmp/unpacked"

if [[ "$(uname -s)" == "Darwin" ]]; then
  rm -rf "$dest/Godot.app"
  mv "$tmp/unpacked/Godot.app" "$dest/Godot.app"
else
  mv "$tmp/unpacked/$asset" "$target"
  chmod +x "$target"
fi

echo "$target"
