# No Bullshit Yatzi

Yatzi, and nothing else: no ads, no purchases, no mini games, no tracking. What it has instead is
a table worth looking at: real 3D dice on wooden boards, in front of cut paper backgrounds.

- 13 fields, three rolls, a bonus of 35 from 63 points in the upper half, solo against your record
  or two players who pass the phone on
- Dice are thrown by real physics; no result is decided beforehand
- Hold "Roll" to shake the dice cup, let go to pour the dice out; a tap does both
- 9 sets of dice, 7 boards and 7 backgrounds, unlocked just by playing
- 4 music themes and 4 sets of sound effects to choose from (or no music at all)
- German and English

Android game built with **Godot 4.8** from the Godot game template (package `com.julvanu.nobullshityatzi`).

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
- `tools/art/README.md`: how the textures and sounds are made
- `docs/PERFORMANCE.md`: performance guidelines
- `docs/RELEASE.md`: Android builds, signing and Play release
