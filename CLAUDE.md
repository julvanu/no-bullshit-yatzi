# CLAUDE.md

Android game **"No Bullshit Yatzi"**, built with **Godot 4.8** and **statically typed GDScript**
from the Godot game template. The template provides boot flow, loading screen, menus, services
and tooling; the game itself lives in `game/`. Template rationale:
`docs/IMPLEMENTATION_PLAN.md`; decisions: `docs/adr/`.

## Engine version

- Pinned in `.godot-version` (currently `4.8-stable`). Use Godot **4.8** APIs only.
- Never use Godot 3 syntax or classes. Common mistakes to avoid:

| Godot 3 (wrong) | Godot 4.8 (right) |
|---|---|
| `yield(obj, "sig")` | `await obj.sig` |
| `connect("sig", obj, "method")` | `sig.connect(method)` / `sig.connect(obj.method)` |
| `emit_signal("sig", a)` | `sig.emit(a)` |
| `export var x`, `onready var y` | `@export var x: T`, `@onready var y: T` |
| `tool` | `@tool` |
| `scene.instance()` | `scene.instantiate()` |
| `KinematicBody2D`, `move_and_slide(vel)` | `CharacterBody2D`, set `velocity`, then `move_and_slide()` |
| `Spatial`, `Position2D`, `YSort` | `Node3D`, `Marker2D`, `y_sort_enabled` |
| `rand_range()`, `stepify()` | `randf_range()`, `snappedf()` |
| `PoolStringArray`, `PoolVector2Array` | `PackedStringArray`, `PackedVector2Array` |
| `File`, `Directory` | `FileAccess`, `DirAccess` |
| `get_tree().change_scene("...")` | use `SceneRouter` (template service) |
| `OS.get_ticks_msec()` | `Time.get_ticks_msec()` |
| `setget` | `var x: int: set = _set_x, get = _get_x` |
| `tween = Tween.new(); add_child(tween)` | `var tween := create_tween()` |

When unsure about an API, check the 4.8 class reference instead of guessing.

## Architecture rules

- **Only `game/` is game-specific.** Everything else (`core/`, `ui/`, `tools/`, CI) is template
  infrastructure that a game should rarely need to change.
- **Autoloads are services, not dumping grounds.** Add new ones only when a concern is truly
  cross-cutting. Current services (autoload name → class in `core/autoload/`):

  | Autoload | Class | Purpose |
  |---|---|---|
  | `Log` | `LogService` | leveled logging (`Log.info(msg, &"Context")`) |
  | `EventBus` | `EventBusService` | app-wide signals: `app_paused`, `app_resumed`, `back_requested` |
  | `Settings` | `SettingsService` | persistent user settings (`get_value`/`set_value`, `register`, `changed`) |
  | `SaveGame` | `SaveGameService` | versioned JSON save slots with migrations, atomic writes, backup |
  | `Audio` | `AudioService` | buses Master/Music/SFX/UI, music crossfade, pooled SFX |
  | `Platform` | `PlatformService` | lifecycle → EventBus, Android back, haptics, safe area |
  | `Updates` | `UpdatesService` | finds and downloads new sideload builds by itself (ADR 0006) |
  | `SceneRouter` | `SceneRouterService` | scene changes: fade, threaded loading, loading screen, back history |
  | `DebugOverlay` | `DebugOverlayService` | performance overlay in debug builds (F3) |

  The class name is always the autoload name + `Service`: a `class_name` equal to an autoload
  name is a conflict. Don't name anything `Logger` (built-in class since Godot 4.5).
- **Services get their dependencies injected** (`audio.settings = ...`) and fall back to
  `get_node_or_null(^"/root/Settings")` in `_ready`. Autoloads are **not** loaded in test runs,
  so a service must work with injected instances.
- **Call down, signal up.** Parents call methods on children; children emit signals. Services
  expose their own signals (`Settings.changed`); `EventBus` is only for app-wide events.
- **Save data** goes through `SaveGame` (plain Godot values only, no Objects). When its layout
  changes, bump `SaveGame.schema_version` and register a migration for the old version.
- **Game settings**: register game-specific keys with `settings.register(&"game/x", default)` in
  `GameSetup.on_boot()` (`game/game_setup.gd`, called by the boot screen before any menu), and
  put their rows (`SettingSlider`, `SettingToggle`, `SettingOption`) into
  `game/settings_rows.tscn`; the settings panel shows and binds them.
- **Scene changes only via `SceneRouter`** (`SceneRouter.go_to(&"id", params, with_loading_screen)`,
  `go_back()`). Never `get_tree().change_scene_*()`. Scene ids live in
  `core/scenes/scene_registry.tres`; the new scene reads `SceneRouter.current_params` in
  `_ready`. Loading is threaded, so no blocking loads on the main thread.
- **Boot flow:** Android splash → `ui/screens/boot/boot.tscn` (main scene; inherits the loading
  screen and looks like the splash) → SceneRouter keeps it as the loading screen while the main
  menu loads → main menu.
- **Data as `Resource`** (`class_name` + `@export` fields, saved as `.tres`) for configuration
  and content.
- **Feature folders**: a screen's `.tscn`, `.gd` and local assets live together
  (`ui/screens/<name>/`).
- **Composition over inheritance**, pragmatically. No ECS framework is imposed.
- **No third-party runtime dependencies** in the template core. Store/ads/analytics go behind
  `Platform` interfaces (see the plan, section 6).

## Folder layout

```
core/autoload/   services registered as autoloads
core/platform/   platform abstraction (Android, desktop) and service interfaces
core/update/     in-game updates for sideload releases (AppUpdater, UpdateManifest)
core/util/       small reusable helpers (object pool, ...)
ui/theme/        design tokens, ThemeBuilder, generated theme.tres, fonts
ui/components/   reusable UI controls; UiKit (UI built in code); guide/ (first-time guides)
ui/screens/      boot/, loading/, main_menu/, settings/, credits/
game/            THE GAME: game_root.tscn/.gd implements the GameRoot contract
assets/          global audio, textures, shaders
localization/    translations (de, en)
tests/unit/      gdUnit4 unit tests;  tests/integration/  flow tests
tools/           scripts (check, test, export, run on device, new game)
docs/            plan, ADRs, guides, dev workflow
```

## GDScript conventions

- **Static typing everywhere.** Every enabled GDScript warning (untyped declarations, unsafe
  access, unused variables, integer division, ...) is configured as an **error** in
  `project.godot`, because headless runs only report errors. A test guards this. Don't relax
  these settings; fix the code. `:=` inference is fine when the type is obvious. `unsafe_cast`
  is off on purpose (`x as T` is fine).
- Where a warning is intentional, silence that one spot with `@warning_ignore("name")` and a
  comment that gives the reason (for example `unused_signal` on `EventBus` signals).
- Naming: files and folders `snake_case`; `class_name` in `PascalCase`; functions and variables
  `snake_case`; constants and enum values `UPPER_SNAKE_CASE`; private members start with `_`;
  signals in past tense (`settings_changed`).
- Order inside a script: `class_name`, `extends`, `##` doc comment, signals, enums, constants,
  `@export` vars, public vars, private vars, `@onready` vars, built-in callbacks (`_ready`, ...),
  public methods, private methods.
- One `class_name` per file. Keep files small (aim for under 300 lines).
- Document public APIs with `##` doc comments.
- Node references: `%UniqueName` or `@export var node: Type`. No long `$A/B/C` paths.
- Hot paths (`_process`, `_physics_process`): no allocations, cache node references.
- Indentation: tabs (see `.editorconfig`).

## The game (`game/`)

- `game/game_root.tscn` is the game's entry scene. Its root node extends `GameRoot`
  (`core/game/game_root.gd`, a plain `Node`, so the game may use 2D, 3D or UI below it).
  Here it is `YatziGame`: it connects the rules (`game/rules/`, no nodes), the 3D table
  (`game/stage/`, `DiceStage`), the controls (`game/ui/`, `GameHud`) and the player's progress
  (`game/profile/`, `Profile`, SaveGame slot `profile`).
- **The physics decide the throw.** `DiceStage` gives every die a uniformly random rotation and
  reads the top face once it lies still. `DiceCup` shakes them as real bodies (`stage.shake()`
  until `let_go()`; `throw()` is both at once). Never pick a value first and steer the die to it.
- **Two players** (`YatziDuel`: two `YatziMatch`, passed on after every round): started with the
  parameter `YatziGame.TWO_PLAYERS`. `YatziGame.current` is always the sheet being filled in. The
  game for two is saved under the key `duel` beside the values of the game of one player; neither
  may cost the player the other one. Between turns `TurnPanel` replaces the sheet.
- **Music and sounds** (`game/audio/`): `GameAudio` (created in `GameSetup.on_boot`, lives below
  `Audio`) plays the theme of the setting `game/music`; `SoundSet` is the set of effects of the
  setting `game/sound_set`. Every set has the same cues (`SoundSet.CUES`); play them with
  `StageSounds.play(&"cue")`, never a file directly.
- **Unlocks** come only from statistics (`Catalog`, `Cosmetic`): no currency, no shop, no ads.
  A new die, board or table is one entry in `Catalog`, its textures and two translation keys.
  A table also carries the palette of the whole UI (`TablePalette`).
- Textures, thumbnails and sounds are generated by the scripts in `tools/art/`
  (`tools/art/README.md`). Change the script, not the image.
- Game UI is cut paper (`CutPaper`, `YatziUi`): text and paper colors come from the palette.
  The score sheet is a spiral notepad filled in by hand (`ScoreSheet`, `Ink`); its lines are
  buttons.
- **Nothing may cover the dice** or anything else the player needs at that moment: no control,
  guide card or effect word. `tests/integration/layout_test.gd` checks it for several screens
  and notches; add new overlays there.
- `GameHost` (`ui/screens/game_host/`, scene id `game`) runs it: `load_save_data()` (if a save
  exists) → `start(params)` → `pause()`/`resume()`; autosaves `get_save_data()` to the SaveGame
  slot `game` on pause, app background, exit and finish. The game emits `exit_requested` to go
  back to the menu, or `finished(result)` (the menu receives `{"result": result}`).
- **Back** goes to the game first: `GameRoot.handle_back()` returns true if the game handled it
  (closed one of its screens). The base skips a showing guide, so overrides start with
  `if super(): return true`.
- Pausing uses `get_tree().paused`. The game runs with `PROCESS_MODE_PAUSABLE`; give nodes that
  must keep running (for example its own pause animations) `PROCESS_MODE_ALWAYS`.
- Game input: use `_unhandled_input` (UI gets the event first). Touch arrives as
  `InputEventScreenTouch`/`InputEventScreenDrag`; on desktop the mouse is converted to touch.
- `game/game_setup.gd` (`GameSetup.on_boot(settings, save_game, router, audio)`) is the game's boot
  hook: register settings, extra scene ids (`router.register`) and save migrations there.
- More scenes inside the game (levels, result screen) can be swapped by the game itself or
  registered with the router and opened with `SceneRouter.go_to`.
- **Admin mode** (setting `SettingsService.ADMIN_MODE`): the settings screen's "Admin" switch
  asks for the admin password (`enable_admin_mode()` checks it). `ADMIN_PASSWORD_SHA256` in
  `SettingsService` is empty here, so there is no admin mode and no switch: the repository is
  public. Never write a real password into code or tests. The host calls `GameRoot.set_admin_mode(enabled)` before loading and whenever it
  changes; the game overrides it (calling `super`) to unlock everything a player would have to
  earn. Don't write admin unlocks into the save data, so switching it off restores the real
  progress.

## In-game guide (required for every game)

Every game explains its gameplay and each special feature **the first time the player meets
it**. Full rules: `docs/adr/0003-in-game-guides.md`.

- **Always skippable:** a visible "Skip" button on every step; back, Escape and gamepad B skip
  too. Skipping ends the guide and counts as seen. A guide never blocks the game.
- **First time only:** the guides seen are remembered in the setting `guide/seen`
  (`SettingsService.GUIDES_SEEN`); "Show guides again" in the settings resets it.
- **Placement:** an intro overlay before or over the start screen on the first launch, at the
  start of the first game or level, or in game when a feature is first used or unlocked.
- **Short:** about three steps per guide, one sentence each; point at the real control.
  Pause the game while a guide covers the action (third argument of `offer`).
- **Do it right away:** a step that tells the player to do something is a task
  (`GuideStep.task`): they can do it right where the guide points, the guide then goes on by
  itself, and nothing else is possible meanwhile.
- Texts are translation keys (en, de). Tests: shown once, not again, skip marks it seen, reset.
- A new player-facing feature is not done without its guide (pull request checklist).

The template provides everything but the content (`ui/components/guide/`):

- `GameRoot.guides` is the game's `GuideOverlay` (created on first use, above the game and below
  the pause button). `guides.offer(id, steps, pause)` shows a guide unless it was seen; call it
  every time the player meets the feature. Guides offered meanwhile wait. `pause` (the game
  itself or the level's node) stops processing until the guide ends; if that node is freed, the
  guide is dropped unseen.
- `GuideStep.make(text_key, target)`: the target is a `Control`, a `Rect2` or a `Callable`
  returning a `Rect2` (global coordinates, asked every frame, for things that move); none centers
  the card.
- `.task(done, practice)` makes a step a task: touches inside the highlight reach the game, which
  runs during that step, and the signal `done` moves the guide on (call it again for a second
  signal). If more than the task would be possible, `practice(true/false)` tells the game to hold
  the rest back. `.anywhere()`: the whole screen counts, not only the highlight.
- `.at_bottom()` puts the card at the bottom of the screen, when it would cover something the
  player needs next to the target.
- **Add a guide:** an id and a steps function in the game's guide class (`game/yatzi_guides.gd`
  shows the pattern), the texts in `localization/strings.csv`, one `offer` where the feature
  first appears, and a flow test (`tests/integration/guide_flow_test.gd`).
- Outside the game (a menu), add a `GuideOverlay` as the last child of the screen and call its
  `skip()` from `on_back()` while `is_showing()`.
- `GuideCard` is the card, `GuideSpotlight` the dimming, frame and arrow (token `color_guide`).

## UI

- **Look:** change `ui/theme/design_tokens.tres` (colors, font, sizes, radii, spacing) and
  `design_tokens_light.tres`, then run `tools/build_theme.sh`. Never edit `ui/theme/theme.tres`
  and `theme_light.tres` by hand; they are generated by `ThemeBuilder` and a test checks that
  they match the tokens. Avoid `theme_override_*` in
  scenes; use a type variation: `TitleLabel`, `HeadingLabel`, `MutedLabel`, `PrimaryButton`,
  `SecondaryButton`, `CardPanel`, `DropdownButton` (new ones go into `ThemeBuilder`).
- **Dark mode** (`SettingsService.DARK_MODE`, on by default like the splash): `ThemeSwitch` swaps
  the contents of the project theme and the clear color, so every control and the background
  follow at once. `design_tokens.tres` is the dark look, `design_tokens_light.tres` the light one:
  change shared values (font, sizes, primary color) in both. No fixed colors in scenes; code that
  draws or keeps a theme item reads it with `get_theme_*()` in `_draw` or again on
  `NOTIFICATION_THEME_CHANGED`. A game's own painted world keeps its colors.
- **Screens** extend `ScreenBase` (back handling, enter animation) and use `SafeAreaContainer`
  as their content root (`MaxWidthContainer` inside it for text and forms).
  `SafeAreaContainer` also keeps text fields in sight: a focused `LineEdit`/`TextEdit` is
  scrolled into view, and while the on-screen keyboard is open (Android draws it over the game)
  the content ends above it and slides up if the field is still covered (`avoid_keyboard`).
  So put text fields under a `SafeAreaContainer`, inside a `ScrollContainer` where possible.
  Override `on_back()`; Android back, Escape and gamepad B all end up there. The router injects
  itself into a new screen's `router` property, so screens work without autoloads in tests.
- **UI built in code** uses `UiKit` (`button`, `label`, `row`, `column`, `safe_root`,
  `pass_touches` for entries of scrolling lists, ...). Put a game's own helpers in a class that
  extends it, in `game/`.
- **Buttons** are `Button` nodes with the `AppButton` script (click sound, haptics, press
  animation). Settings rows: `SettingSlider`, `SettingToggle`, `SettingOption` with a `key`;
  they bind to `Settings` and follow changes (also from "reset"). `SettingOption` opens its
  choices as buttons right below the row, not in Godot's popup window (on phones that popup
  could show no choices or ignore a slightly moving tap). `AdminModeSection` is the
  password-guarded admin mode switch.
- **Texts** are translation keys (`MENU_PLAY`) in `localization/strings.csv` (columns `en`,
  `de`). Controls translate their `text` automatically; set `auto_translate_mode = 2`
  (disabled) on labels that show data (names, numbers). A test fails when a key used in
  `ui/`, `game/` or `core/` is missing or a language column is empty.
- Variable fonts: `FontVariation.variation_opentype` needs the **numeric** OpenType tag as key
  (`ThemeBuilder.WEIGHT_AXIS`); the string `"wght"` is silently ignored.
- Touch targets at least `touch_target` (128 px ≈ 48 dp) high.

## Scenes and resources

- Keep `.tscn` files small and structural. Put logic in scripts.
- When creating a `.tscn` or `.tres` by hand, **don't invent `uid://` values**. Reference by
  `res://` path and let Godot assign UIDs (`godot --headless --import`).
- Commit `*.uid` and `*.import` files. Never commit `.godot/`.

## Commands

Setup once per machine: `pip install -r requirements-dev.txt`, `tools/install_godot.sh`
(downloads the pinned Godot into `~/.cache/godot`), `pre-commit install`.

```bash
tools/check.sh          # ALL gates: format, lint (gdlint + shellcheck), import + parse check, tests
tools/check.sh --fix    # same, but apply gdformat
tools/check.sh --fast   # skip tests (quick feedback)
tools/test.sh [res://tests/unit/foo_test.gd]   # gdUnit4 suites; reports in build/reports/tests
tools/build_theme.sh    # regenerate the dark and light theme from the design tokens
tools/screenshot.sh [--scene res://x.tscn] [--times 0.5,2] [--size 540x960]  # PNGs in build/screenshots
tools/new_game.py --name "X" --package com.me.x [--orientation landscape]   # template → game
```

- Run `tools/check.sh` before every commit; CI (`.github/workflows/ci.yml`) runs the same script.
- **Claude Code hook** (`.claude/settings.json` → `tools/claude_hook.sh`): after every edit to a
  project `.gd` file it auto-formats it, lints it and parse-checks it with Godot. If it reports
  problems, fix them before moving on. The hook may reformat the file, so re-read it before the
  next edit.
- Godot binary lookup: `$GODOT`, then the cached pinned version, then `godot` on `PATH`.
- Godot exits with code 0 even after `SCRIPT ERROR` or `Parse Error`. The scripts in `tools/`
  parse the output for you; when calling Godot directly, read the output.
- `check.sh` includes a **smoke run**: it starts the real app headless and requires the log line
  `Scene changed: main_menu` with no errors or warnings.
- **Look at your UI work.** After changing anything visual, run `tools/screenshot.sh` and view
  the PNGs (Read tool). It renders with OpenGL under a virtual display (xvfb), so it works
  without a screen.
- `check.sh` includes an **export check** (`tools/export_check.sh`, about 10 s, no export
  templates needed): it exports the game's files as a `.pck` and compares every stored property
  of every scene node and resource with the project. The tests only see the project, so this is
  what catches properties the export loses (see Known engine issues).
- `tools/parse_check.tscn` loads every project script, scene and resource and checks that their
  dependencies exist. It runs as a scene so that autoload names resolve. This catches broken
  `res://` references in hand-edited `.tscn` files.
- **Skills** (`.claude/skills/`): `new-game` (set up a game from the template), `new-screen`,
  `add-service`, `release`. Guides: `docs/NEW_GAME.md`, `docs/PERFORMANCE.md`, `docs/RELEASE.md`.

## Tests

- **Test-driven development is the standard** (`docs/adr/0004-test-driven-development.md`).
  For every new feature and every bug fix, first write a test that shows the goal is reached
  (the feature works, the bug is gone; for a bug, reproduce what the user saw), run it and see
  it **fail for the right reason** (an assertion about behaviour; add empty API stubs first if
  it doesn't compile). Then implement, run the test again and repeat until it passes. Then
  refactor and run `tools/check.sh`. A fix without a test that failed before it is not done.
  For visual work, also look at screenshots: if they show a problem the test missed, tighten
  the test first. The pull request says how the test failed before the change.
- Framework: **gdUnit4** (vendored in `addons/gdUnit4`, MIT). Suites live in `tests/unit/` and
  `tests/integration/`, named `<subject>_test.gd`, `extends GdUnitTestSuite`, test functions
  start with `test_`.
- Every service and every non-trivial piece of logic gets unit tests. User flows get integration
  tests.
- Autoloads don't exist in test runs: create the service under test with `.new()`, inject its
  dependencies, `add_child()` it if it needs `_ready`, and wrap it in `auto_free()`.
- File-based tests use a unique temp dir per test:
  `create_temp_dir("name/%d" % Time.get_ticks_usec())`. gdUnit doesn't clean it between tests.
- Tests run headless with `--ignoreHeadlessMode`: real input events aren't delivered headless.
  Test logic directly, or simulate input with gdUnit's scene runner.
- Don't edit files inside `addons/`; they're vendored. Upgrade by replacing the whole folder.

## Android

- Default orientation **portrait** (1080×1920 base, stretch `canvas_items` / `expand`). Layouts
  must use containers and anchors so landscape works too.
- Renderer **Mobile** (Vulkan) with automatic OpenGL 3 fallback.
- Android back button: `application/config/quit_on_go_back=false`; it arrives as
  `EventBus.back_requested` and ends in `ScreenBase.on_back()`.
- Export presets (`export_presets.cfg`): `Android APK` (debug, no Gradle) and `Android Play`
  (Gradle, signed AAB, target SDK 36). Both arm64 only, Godot boot splash off, Android 12 splash
  icon from `assets/branding/android/`. `tests/unit/export_presets_test.gd` guards them.
- Commands: `tools/export_android.sh [--release | --release-apk]`, `tools/run_on_device.sh [--export] [--logcat]`,
  `tools/install_export_templates.sh`, `tools/verify_android_package.py <apk>` (16 KB check).
  Details and release steps: `docs/RELEASE.md`.
- The non-Gradle preset must leave `gradle_build/target_sdk` empty (Godot refuses the export
  otherwise); the template APK already targets SDK 36.
- Signing secrets never go into the repo: keystores via `GODOT_ANDROID_KEYSTORE_{DEBUG,RELEASE}_
  {PATH,USER,PASSWORD}` environment variables or GitHub secrets.
- `DebugOverlay` (autoload, debug builds only): FPS, frame time, draw calls, memory. Toggle with
  F3 or the "Show performance overlay" setting.
- **Sideload releases and in-game updates** (ADR 0005, ADR 0006, `docs/RELEASE.md`): every merge
  to `main` publishes a signed APK and `latest.json` as a release of this public repository
  (`.github/workflows/publish_apk.yml`, `tools/sideload_release.py`; dormant without the signing
  secrets). `Updates` looks for a new build and downloads it by itself, the menu offers it;
  `AppUpdater` (`core/update/`) does the work (SHA-256, `Platform.install_apk`), and
  `UpdateSection` (settings) shows it and switches it off. Only CI-stamped builds (project settings
  `updates/build_number`, `updates/manifest_url`) on Android show the section; never commit
  stamped values. The `Android Play` preset must not get `REQUEST_INSTALL_PACKAGES`.

## Known engine issues (Godot 4.8)

- A threaded load leaks one internal ResourceLoader token per resource it pulls in through
  `preload` (reported at exit as `Leaked instance: RefCounted:… - Reference count: 0`). It is
  bounded and harmless; `tools/check.sh` tolerates exactly this line and nothing else.
- `load_threaded_request(..., use_sub_threads = true)` leaks at exit; `SceneRouter` keeps it off.
- Reloading the running script with `CACHE_MODE_IGNORE` crashes the VM (`parse_check` skips
  itself).
- The export drops `PackedStringArray` properties of scene nodes and turns typed arrays
  (`Array[String]`) into untyped ones. In the project everything looks fine; in the APK the
  property is empty (the settings dropdowns showed no values and no choices). Use an untyped
  `Array` for list properties set in a `.tscn`; `tools/export_check.sh` catches it.

- Android: `DisplayServer.virtual_keyboard_get_height()` keeps its last value when the keyboard
  goes away without an animation (the game was opened from the launcher's search), and every
  screen ended in the middle. `SafeAreaContainer` therefore makes room for the keyboard only while
  a text field has the focus, and `PlatformService.compute_safe_rect` ignores a safe area that
  takes more than a quarter of the screen. `tests/integration/full_screen_test.gd` checks every
  screen; add new screens there.

## Git and development workflow

Details: `docs/DEV_WORKFLOW.md`, decisions: `docs/adr/0002-feature-branches-and-pull-requests.md`,
`docs/adr/0004-test-driven-development.md`.

- **Never commit or push to `main`.** Every change is developed on a feature branch
  (`<type>/<topic>`, for example `feat/hangar-shop`; Claude Code uses `claude/...`) and reaches
  `main` **only through a merged pull request** with green CI. No hotfix exception; releases are
  pull requests too (tag the merge commit afterwards).
- Start from the latest `main`; one topic per branch and pull request.
- **Test first** (TDD, see Tests): failing test → implementation → green → refactor.
- **Pull requests are opened automatically:** as soon as the work is done and `tools/check.sh`
  passes, push the branch and open a pull request against `main` without asking (fill in
  `.github/pull_request_template.md`, title as a Conventional Commit).
- **Merging is always manual, by the user.** Never merge a pull request, never enable
  auto-merge, never push the merge yourself.
- Guards: `pre-commit install` adds hooks that refuse commits and pushes to `main`; the CI job
  "Merged via pull request" fails on pushes to `main` that did not come from a pull request.
  Don't bypass them (`--no-verify`).
- Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`, `test:`, `refactor:`, `ci:`).
- Don't commit build output, keystores or `export_credentials.cfg`.
