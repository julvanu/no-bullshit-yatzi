# Starting a new game from the template

Goal: a renamed, running game skeleton in under ten minutes. Everything game-specific goes into
`game/`; the rest of the repository is template infrastructure.

## 1. Create the repository

One-time, on GitHub: open the template repository → Settings → General → tick
**Template repository**. After that:

1. On the template's page: **Use this template → Create a new repository** (private is fine).
2. Clone the new repository and open a terminal in it.

Without the template flag, copy the files instead (`git clone`, delete `.git`, `git init`).

## 2. Rename and configure

```bash
pip install -r requirements-dev.txt
export GODOT="$(tools/install_godot.sh)"
pre-commit install                # also refuses commits and pushes to main
git switch -c chore/setup-game    # all work happens on feature branches

tools/new_game.py --name "My Game" --package de.yourname.mygame \
  [--orientation landscape] [--primary-color "#4ec9f2"]
tools/build_theme.sh          # only if you changed the color
tools/check.sh
git commit -am "chore: set up game from template"
git push -u origin chore/setup-game   # then open a pull request and merge it
```

From here on every change follows `docs/DEV_WORKFLOW.md`: feature branch → pull request →
green CI → merge. On GitHub, also tick Settings → General → "Automatically delete head
branches" (and add a branch ruleset for `main` if your plan offers it).

`tools/new_game.py` sets the game name, version 0.1.0, orientation and base resolution
(`project.godot`), the Android package name (`export_presets.cfg`), the primary color
(`ui/theme/design_tokens.tres`, `design_tokens_light.tres`), and replaces `README.md` and the intro of `CLAUDE.md`.
`--dry-run` lists the files it would change.

The package name is permanent once the game is on Google Play. Use a reverse domain you control
(lowercase, for example `de.yourname.mygame`).

## 3. Make it yours

| What | Where |
|---|---|
| Game code and scenes | `game/` (entry: `game/game_root.tscn`, root extends `GameRoot`) |
| Colors, font, sizes, spacing | `ui/theme/design_tokens.tres` (dark mode) and `design_tokens_light.tres`, then `tools/build_theme.sh` |
| App icon | `icon.svg` (also the launcher icon) |
| Boot screen logo | `assets/branding/logo.svg` |
| Adaptive icon, themed icon, splash | `assets/branding/android/*.svg` (keep the safe zones noted in the files) |
| Texts (en, de) | `localization/strings.csv` (`CREDITS_GAME` is the game's own credit line) |
| Boot-time setup | `game/game_setup.gd` (`GameSetup.on_boot`): register game settings, extra scene ids and save-data migrations before the menu appears |
| Game settings | `settings.register(&"game/difficulty", 1)` in `GameSetup.on_boot`, plus a `SettingOption` row in `game/settings_rows.tscn` |
| Admin mode (unlock everything for testing) | override `set_admin_mode(enabled)` in `game/game_root.gd` (call `super`) and unlock levels/items while it is on, without saving that; the password is checked against `SettingsService.ADMIN_PASSWORD_SHA256` (`printf %s 'new' \| sha256sum` to change it; empty: no admin mode) |
| More screens | `ui/screens/<name>/` with a `ScreenBase` script, registered in `core/scenes/scene_registry.tres` |

Replace the example game: delete the counter in `game/game_root.gd`/`.tscn` and implement the
`GameRoot` methods your game needs (`start`, `pause`, `resume`, `get_save_data`,
`load_save_data`). Remove `test_example_game_counts_and_saves` from
`tests/unit/ui/game_host_test.gd`, adapt `tests/integration/guide_flow_test.gd` to your guides,
drop the `GUIDE_EXAMPLE_*` texts, and add tests for your own logic in `tests/`.

## 4. In-game guide

Every game needs a short, always skippable guide that explains the gameplay and each special
feature the first time the player meets it: as an intro overlay on the first launch, at the
start of the first game, or in game when a feature is first used or unlocked. Plan it together
with the gameplay; rules in `docs/adr/0003-in-game-guides.md`.

The template brings the overlay, the memory of guides seen and "Show guides again" in the
settings. You write the steps (replace `game/yatzi_guides.gd`), their texts, and one call where
the feature first appears: `guides.offer(MyGuides.SHOP, MyGuides.shop(buy_button), self)`. How it
works: `CLAUDE.md`, "In-game guide".

## 5. Things to decide early

- **2D or 3D:** both work below `GameRoot`. The renderer is Mobile (Vulkan, OpenGL fallback).
- **Orientation:** portrait or landscape (`tools/new_game.py --orientation`). Menus adapt to
  both.
- **Save data layout:** what `get_save_data()` returns. When it changes later, bump
  `SaveGame.schema_version` and register a migration.
- **Guide moments:** which features need a first-time explanation, and where it appears.
- **Content as data:** levels, items, enemies as `Resource` classes saved as `.tres`.

## 6. Working with Claude Code

`CLAUDE.md` holds the rules. The skills in `.claude/skills/` cover repeated tasks: `new-game`
(this guide), `new-screen`, `add-service` and `release`. After every `.gd` edit a hook formats,
lints and parse-checks the file; `tools/check.sh` runs all gates. Claude Code works on its own
branch and hands changes over as pull requests.

## 7. On the phone

For yourself, friends and family: set up sideload releases once (`docs/RELEASE.md`, "Sideload
releases with in-game updates"): a public `<repo>-releases` repository, the signing key and
one token as repository secrets. Then every merge publishes an APK that updates itself from the
game's settings.

`tools/run_on_device.sh --export --logcat`, or download the APK from the CI run. Details and
the Play release: `docs/RELEASE.md`. Performance guidelines: `docs/PERFORMANCE.md`.
