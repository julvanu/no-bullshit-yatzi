#!/usr/bin/env bash
# Installs the Android export templates of the pinned Godot version from the official GitHub
# release into Godot's template folder. Only the Android files are kept (the full archive has
# every platform and is about 1.4 GB; it is downloaded once and deleted after extraction).
# Prints the template folder.
set -euo pipefail
# shellcheck source=_common.sh
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

template_version="${GODOT_VERSION/-/.}" # 4.8-stable -> 4.8.stable
case "$(uname -s)" in
  Darwin) templates_root="$HOME/Library/Application Support/Godot/export_templates" ;;
  *) templates_root="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates" ;;
esac
target="$templates_root/$template_version"
needed=(android_debug.apk android_release.apk android_source.zip version.txt)

complete=1
for file in "${needed[@]}"; do
  [[ -f "$target/$file" ]] || complete=0
done
if [[ $complete -eq 1 ]]; then
  log_ok "Android export templates already installed" >&2
  echo "$target"
  exit 0
fi

url="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
archive="$GODOT_CACHE_DIR/$GODOT_VERSION/export_templates.tpz"
mkdir -p "$(dirname "$archive")" "$target"
if [[ ! -f "$archive" ]]; then
  log_step "Downloading $url (about 1.4 GB)" >&2
  curl -fL --retry 3 -o "$archive.part" "$url"
  mv "$archive.part" "$archive"
fi
log_step "Extracting Android templates to $target" >&2
unzip -o -j -q "$archive" \
  'templates/android_debug.apk' 'templates/android_release.apk' \
  'templates/android_source.zip' 'templates/version.txt' -d "$target"
if [[ "$(tr -d '[:space:]' < "$target/version.txt")" != "$template_version" ]]; then
  log_fail "Unexpected template version in $target/version.txt" >&2
  exit 1
fi
[[ "${KEEP_TEMPLATE_ARCHIVE:-0}" == "1" ]] || rm -f "$archive"
log_ok "Android export templates installed" >&2
echo "$target"
