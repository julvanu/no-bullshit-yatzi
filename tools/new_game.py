#!/usr/bin/env python3
"""Turns a fresh copy of the template into a concrete game.

Usage:
  tools/new_game.py --name "Light Puzzle" --package de.example.lightpuzzle
                    [--orientation portrait|landscape] [--primary-color "#4ec9f2"]
                    [--dry-run]

It changes:
  - project.godot: game name, description, version 0.1.0, orientation and base resolution
  - export_presets.cfg: package name and version code 1 in both Android presets
  - ui/theme/design_tokens.tres and design_tokens_light.tres: primary color (then rebuild the
    themes with tools/build_theme.sh)
  - README.md: replaced by a short README for the game
  - CLAUDE.md: the intro now names the game
Run it once, right after creating the repository from the template. See docs/NEW_GAME.md.
"""

from __future__ import annotations

import argparse
import re
import sys
import textwrap
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKAGE_PATTERN = re.compile(r"^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$")
COLOR_PATTERN = re.compile(r"^#?[0-9a-fA-F]{6}$")
RESOLUTIONS = {
    # orientation: (handheld/orientation value, base viewport, desktop window override)
    "portrait": (1, (1080, 1920), (540, 960)),
    "landscape": (0, (1920, 1080), (960, 540)),
}


def set_ini_value(text: str, section: str, key: str, value: str) -> str:
    """Sets key=value inside [section] of a Godot config file, adding it if missing."""
    lines = text.split("\n")
    start = next((i for i, line in enumerate(lines) if line == f"[{section}]"), None)
    if start is None:
        return text.rstrip("\n") + f"\n\n[{section}]\n\n{key}={value}\n"
    end = next(
        (i for i in range(start + 1, len(lines)) if lines[i].startswith("[")), len(lines)
    )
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


def godot_color(hex_color: str) -> str:
    hex_color = hex_color.lstrip("#")
    r, g, b = (int(hex_color[i : i + 2], 16) / 255.0 for i in (0, 2, 4))
    return f"Color({r:.6g}, {g:.6g}, {b:.6g}, 1)"


def update_project(text: str, name: str, orientation: str) -> str:
    handheld, (vw, vh), (ww, wh) = RESOLUTIONS[orientation]
    text = set_ini_value(text, "application", "config/name", quote(name))
    text = set_ini_value(text, "application", "config/description", quote(name))
    text = set_ini_value(text, "application", "config/version", quote("0.1.0"))
    text = set_ini_value(text, "display", "window/size/viewport_width", str(vw))
    text = set_ini_value(text, "display", "window/size/viewport_height", str(vh))
    text = set_ini_value(text, "display", "window/size/window_width_override", str(ww))
    text = set_ini_value(text, "display", "window/size/window_height_override", str(wh))
    return set_ini_value(text, "display", "window/handheld/orientation", str(handheld))


def update_presets(text: str, package: str) -> str:
    text = re.sub(
        r'^package/unique_name=".*"$', f"package/unique_name={quote(package)}", text, flags=re.M
    )
    return re.sub(r"^version/code=\d+$", "version/code=1", text, flags=re.M)


def update_tokens(text: str, color: str) -> str:
    line = f"color_primary = {godot_color(color)}"
    if re.search(r"^color_primary = .*$", text, flags=re.M):
        return re.sub(r"^color_primary = .*$", line, text, flags=re.M)
    return text.rstrip("\n") + f"\n{line}\n"


def readme(name: str, package: str) -> str:
    return f"""# {name}

Android game built with **Godot 4.8** from the Godot game template (package `{package}`).

## Develop

```bash
pip install -r requirements-dev.txt
export GODOT="$(tools/install_godot.sh)"
pre-commit install

tools/check.sh                           # format, lint, parse check, smoke run, tests
"$GODOT" --path . -e                     # open in the editor
tools/run_on_device.sh --export --logcat # build, install and start on a USB device
```

The game lives in `game/` (entry: `game/game_root.tscn`, a `GameRoot`). Boot, menus, settings,
saving and Android export come from the template.

## Docs

- `CLAUDE.md`: architecture and coding rules (for AI agents and humans)
- `docs/DEV_WORKFLOW.md`: feature branches, changes reach `main` only via pull request
- `docs/NEW_GAME.md`: what to adapt in a new game (including the required in-game guide)
- `docs/PERFORMANCE.md`: performance guidelines
- `docs/RELEASE.md`: Android builds, signing and Play release
"""


def update_claude_md(text: str, name: str) -> str:
    old_intro = text.split("\n\n", 2)
    if len(old_intro) < 3 or not old_intro[1].startswith("Template repository"):
        return text
    intro = textwrap.fill(
        f'Android game **"{name}"**, built with **Godot 4.8** and **statically typed GDScript** '
        "from the Godot game template. The template provides boot flow, loading screen, menus, "
        "services and tooling; the game itself lives in `game/`. Template rationale: "
        "`docs/IMPLEMENTATION_PLAN.md`; decisions: `docs/adr/`.",
        width=96,
    )
    return "\n\n".join([old_intro[0], intro, old_intro[2]])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--name", required=True, help="display name of the game")
    parser.add_argument("--package", required=True, help="Android package, e.g. de.me.game")
    parser.add_argument("--orientation", choices=RESOLUTIONS, default="portrait")
    parser.add_argument("--primary-color", help="accent color as #rrggbb")
    parser.add_argument("--dry-run", action="store_true", help="only list the changes")
    args = parser.parse_args()

    name = args.name.strip()
    if not name:
        parser.error("--name must not be empty")
    if not PACKAGE_PATTERN.match(args.package) or args.package.startswith("com.example."):
        parser.error(
            "--package must look like 'de.yourname.game' (lowercase, at least two parts, "
            "not com.example)"
        )
    if args.primary_color and not COLOR_PATTERN.match(args.primary_color):
        parser.error("--primary-color must look like #4ec9f2")

    changes: dict[Path, str] = {}

    def change(relative: str, transform) -> None:
        path = ROOT / relative
        old = path.read_text(encoding="utf-8")
        new = transform(old)
        if new != old:
            changes[path] = new

    change("project.godot", lambda t: update_project(t, name, args.orientation))
    change("export_presets.cfg", lambda t: update_presets(t, args.package))
    if args.primary_color:
        for tokens in ("design_tokens.tres", "design_tokens_light.tres"):
            change(f"ui/theme/{tokens}", lambda t: update_tokens(t, args.primary_color))
    change("README.md", lambda _t: readme(name, args.package))
    change("CLAUDE.md", lambda t: update_claude_md(t, name))

    for path in changes:
        print(f"{'would change' if args.dry_run else 'changed'} {path.relative_to(ROOT)}")
        if not args.dry_run:
            path.write_text(changes[path], encoding="utf-8")
    if args.dry_run:
        return 0
    steps = [
        "tools/build_theme.sh" if args.primary_color else None,
        "replace icon.svg, assets/branding/logo.svg and assets/branding/android/*.svg",
        "tools/check.sh",
        "git switch -c chore/setup-game  (never commit on main, docs/DEV_WORKFLOW.md)",
        "git commit -am 'chore: set up game from template'",
        "git push -u origin chore/setup-game, then open and merge a pull request",
    ]
    print("\nNext steps (docs/NEW_GAME.md):")
    for number, step in enumerate([s for s in steps if s], start=1):
        print(f"  {number}. {step}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
