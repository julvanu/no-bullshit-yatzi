---
name: add-service
description: Add a new app-wide service (autoload) to the Godot template, such as achievements, analytics or a store wrapper, with dependency injection and tests. Use when the user asks for a new cross-cutting system or a platform integration.
---

# Add a service (autoload)

First check that it is really cross-cutting. Game-only logic belongs in `game/`; a helper without
state belongs in `core/util/` as a `RefCounted` or static functions.

Test first (`docs/adr/0004-test-driven-development.md`): write the tests from step 5 before the
service, run them and see them fail, then implement until they pass.

1. File `core/autoload/<name>.gd`. The autoload is `PascalCase` (`Achievements`), the class is the
   autoload name + `Service` (`class_name AchievementsService`); a class_name equal to the autoload
   name conflicts.
2. Structure:

   ```gdscript
   class_name AchievementsService
   extends Node
   ## What the service does and how to call it (`Achievements.unlock(&"first_win")`).

   signal unlocked(id: StringName)

   ## Injected in tests; otherwise the autoload is used.
   var settings: SettingsService


   func _ready() -> void:
   	if settings == null:
   		settings = get_node_or_null(^"/root/Settings") as SettingsService
   ```

   Dependencies are injectable properties with a `get_node_or_null` fallback, because autoloads
   don't exist in test runs. Emit the service's own signals; use `EventBus` only for app-wide
   events. Persistent data goes through `SaveGame` or `Settings`.
3. Third-party SDKs (Play Games, billing, ads, analytics): define the service's API in
   `core/platform/` with a no-op default implementation, and select the real one only on Android
   (`Platform.is_android()`) so desktop runs and tests work without the SDK.
4. Register in `project.godot` under `[autoload]` after the services it uses:
   `Achievements="*res://core/autoload/achievements.gd"`. Order = initialization order.
5. Tests in `tests/unit/core/<name>_service_test.gd`: create with `.new()`, inject fakes,
   `add_child()`, `auto_free()`. File-based tests use
   `create_temp_dir("<name>/%d" % Time.get_ticks_usec())`.
6. Add the service to the autoload table in `CLAUDE.md` and to plan section 3.3.
7. `tools/check.sh` (the smoke run fails on any error or warning at startup).
