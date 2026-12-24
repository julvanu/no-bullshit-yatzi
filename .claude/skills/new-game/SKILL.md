---
name: new-game
description: Turn a fresh copy of this Godot game template into a concrete game (name, Android package, orientation, colors, icons, game/ folder). Use right after a repository was created from the template, or when the user asks to set up or rename the game.
---

# Set up a new game from the template

Follow `docs/NEW_GAME.md`. Never work on `main`: create a branch first (for example
`chore/setup-game`) and hand the result over as a pull request (`docs/DEV_WORKFLOW.md`).
In short:

1. Ask the user for anything they haven't given: game name, Android package
   (reverse domain, lowercase, not `com.example`), orientation (portrait or landscape),
   accent color (optional).
2. Run `tools/new_game.py --name "<name>" --package <package> [--orientation landscape]
   [--primary-color "#rrggbb"]`. Use `--dry-run` first if unsure.
3. If the color changed: `tools/build_theme.sh`.
4. `tools/check.sh` must pass. Then `tools/screenshot.sh` (and with `--size 960x540` for
   landscape) and look at the PNGs.
5. Icons and logo are SVGs: `icon.svg`, `assets/branding/logo.svg`,
   `assets/branding/android/*.svg`. Keep the canvas sizes and safe zones described in the files'
   comments; keep the splash icon and boot logo the same visible size.
6. Replace the example game in `game/` only when the user describes their game. Keep
   `game/game_root.tscn` as entry scene with a root that extends `GameRoot`; register settings,
   scenes and save migrations in `game/game_setup.gd`. Remove
   `test_example_game_counts_and_saves` from `tests/unit/ui/game_host_test.gd` and the
   `GUIDE_EXAMPLE_*` texts when the example goes away, and adapt
   `tests/integration/guide_flow_test.gd`.
7. Plan the in-game guide with the user when the game is described: which features need a
   first-time explanation and where it appears (intro overlay, first game, contextual).
   It must be skippable (`docs/adr/0003-in-game-guides.md`). Use `GameRoot.guides` and replace
   `game/yatzi_guides.gd`; don't build a new overlay.
8. Commit `chore: set up game from template` on the branch, push it and open a pull request
   right away (no need to ask). Don't merge it: the user merges manually.

Don't change template infrastructure (`core/`, `ui/`, `tools/`) for game-specific needs unless
there is no extension point; prefer `game/` (own setting rows:
`game/settings_rows.tscn`; own UI helpers: a class that extends `UiKit`).
