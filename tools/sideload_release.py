#!/usr/bin/env python3
"""Helpers for the sideload release (.github/workflows/publish_apk.yml, ADR 0005).

  tools/sideload_release.py version
      prints application/config/version from project.godot
  tools/sideload_release.py stamp --build 42 --manifest-url https://github.com/o/r/...
      writes the build number and the manifest URL into project.godot (read by AppUpdater) and
      the build number into the version code of the "Android APK" preset. CI only: don't commit.
      Without --manifest-url the build shows its number but doesn't update itself (test builds).
  tools/sideload_release.py manifest --apk game.apk --build 42 --version 0.1.0 \
          --apk-url https://github.com/o/r/releases/download/... --out latest.json
      writes latest.json (build, version, APK URL, SHA-256, size)
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "project.godot"
PRESETS = ROOT / "export_presets.cfg"
APK_PRESET = "Android APK"
RELEASES_URL = re.compile(r"^https://github\.com/[\w.-]+/[\w.-]+/releases/")


def set_ini_value(text: str, section: str, key: str, value: str) -> str:
    """Sets key=value inside [section] of a Godot config file, adding it if missing."""
    lines = text.split("\n")
    start = next((i for i, line in enumerate(lines) if line == f"[{section}]"), None)
    if start is None:
        return text.rstrip("\n") + f"\n\n[{section}]\n\n{key}={value}\n"
    end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith("[")), len(lines))
    for i in range(start + 1, end):
        if lines[i].startswith(f"{key}="):
            lines[i] = f"{key}={value}"
            return "\n".join(lines)
    insert_at = end
    while insert_at > start + 1 and lines[insert_at - 1] == "":
        insert_at -= 1
    lines.insert(insert_at, f"{key}={value}")
    return "\n".join(lines)


def quote(value: str) -> str:
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def project_version(text: str) -> str:
    match = re.search(r'^config/version="([^"]*)"$', text, flags=re.M)
    if not match or not match.group(1):
        raise SystemExit("application/config/version is not set in project.godot")
    return match.group(1)


def apk_preset_options_section(text: str) -> str:
    for match in re.finditer(r"^\[(preset\.\d+)\]$", text, flags=re.M):
        body = text[match.end() :].split("\n[", 1)[0]
        if re.search(rf'^name="{re.escape(APK_PRESET)}"$', body, flags=re.M):
            return f"{match.group(1)}.options"
    raise SystemExit(f'Export preset "{APK_PRESET}" not found')


def stamp(build: int, manifest_url: str | None) -> None:
    project = PROJECT.read_text(encoding="utf-8")
    project = set_ini_value(project, "updates", "build_number", str(build))
    project = set_ini_value(project, "updates", "manifest_url", quote(manifest_url or ""))
    PROJECT.write_text(project, encoding="utf-8")
    presets = PRESETS.read_text(encoding="utf-8")
    presets = set_ini_value(presets, apk_preset_options_section(presets), "version/code", str(build))
    PRESETS.write_text(presets, encoding="utf-8")


def manifest(apk: Path, build: int, version: str, apk_url: str) -> dict:
    digest = hashlib.sha256()
    with apk.open("rb") as file:
        for chunk in iter(lambda: file.read(1 << 20), b""):
            digest.update(chunk)
    return {
        "build": build,
        "version": version,
        "apk_url": apk_url,
        "sha256": digest.hexdigest(),
        "size": apk.stat().st_size,
    }


def releases_url(value: str) -> str:
    if not RELEASES_URL.match(value):
        raise argparse.ArgumentTypeError("must be https://github.com/<owner>/<repo>/releases/...")
    return value


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("version", help="print the project's version name")
    stamp_parser = commands.add_parser("stamp", help="stamp build number and manifest URL")
    stamp_parser.add_argument("--build", type=int, required=True)
    stamp_parser.add_argument("--manifest-url", type=releases_url)
    manifest_parser = commands.add_parser("manifest", help="write latest.json for an APK")
    manifest_parser.add_argument("--apk", type=Path, required=True)
    manifest_parser.add_argument("--build", type=int, required=True)
    manifest_parser.add_argument("--version", required=True)
    manifest_parser.add_argument("--apk-url", type=releases_url, required=True)
    manifest_parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    if args.command == "version":
        print(project_version(PROJECT.read_text(encoding="utf-8")))
    elif args.command == "stamp":
        if args.build < 1:
            parser.error("--build must be at least 1")
        stamp(args.build, args.manifest_url)
    else:
        data = manifest(args.apk, args.build, args.version, args.apk_url)
        args.out.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
