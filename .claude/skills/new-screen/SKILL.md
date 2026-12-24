---
name: new-screen
description: Add a new full-screen UI screen (for example level select, shop, result screen) following the template's ScreenBase pattern, with scene id, translations and a test. Use when the user asks for a new menu or screen.
---

# Add a UI screen

Test first (`docs/adr/0004-test-driven-development.md`): write the test from step 6 before the
screen, run it and see it fail, then build the screen until it passes.

1. Folder `ui/screens/<name>/` for template-level screens, or `game/<name>/` for game screens.
   Files: `<name>_screen.gd` and `<name>_screen.tscn`.
2. Script:

   ```gdscript
   class_name LevelSelectScreen
   extends ScreenBase
   ## One line on what the screen is for.

   @onready var _back_button: Button = %BackButton


   func _ready() -> void:
   	super()
   	_back_button.pressed.connect(request_back)
   	var params := router.current_params if router != null else {}
   ```

   Override `on_back()` only if back should do something other than `router.go_back()`.
   Use `router` (injected by SceneRouter), never `get_tree().change_scene_*()`.
3. Scene, modelled on `ui/screens/settings/settings_screen.tscn`: root `Control` (full rect)
   with the script → `SafeAreaContainer` → `MaxWidthContainer` (for text and forms) →
   `VBoxContainer`. Buttons are `Button` nodes with `ui/components/app_button.gd` and a
   `theme_type_variation` (`PrimaryButton`, `SecondaryButton` or none). Titles use
   `HeadingLabel`. No `uid://` values, no `theme_override_*` for colors or sizes, unique names
   (`%Name`) for nodes the script uses.
4. Register the scene id: in `core/scenes/scene_registry.tres` for template screens, or with
   `router.register(&"<id>", "res://...")` in `game/game_setup.gd` for game screens.
5. Texts: translation keys (`LEVEL_SELECT_TITLE`) with `en` and `de` in
   `localization/strings.csv`; `auto_translate_mode = 2` on labels that show data.
6. Test in `tests/integration/` like `tests/integration/menu_flow_test.gd`: create a
   `SceneRouterService` with `scene_parent` and zero fade, navigate to the screen, press its
   buttons with `pressed.emit()`, check `current_scene_id`.
7. `tools/check.sh`, then `tools/screenshot.sh --scene res://.../<name>_screen.tscn` in portrait
   and with `--size 960x540`; look at the PNGs.
