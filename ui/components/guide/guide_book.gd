class_name GuideBook
extends RefCounted
## Remembers which in-game guides the player has seen, in the setting [constant SETTING], so
## "Show guides again" in the settings can reset it. Without [member settings] (some tests) it
## remembers them in memory only.

## Setting with the ids of the guides already seen.
const SETTING := SettingsService.GUIDES_SEEN

## Optional; without it the state lives in memory.
var settings: SettingsService

var _seen := PackedStringArray()


func is_seen(id: StringName) -> bool:
	return _ids().has(String(id))


func mark_seen(id: StringName) -> void:
	if is_seen(id):
		return
	var ids := _ids().duplicate()
	ids.append(String(id))
	_store(ids)


## Every guide shows again.
func reset() -> void:
	_store(PackedStringArray())


func _ids() -> PackedStringArray:
	return settings.get_value(SETTING) as PackedStringArray if settings != null else _seen


func _store(ids: PackedStringArray) -> void:
	if settings != null:
		settings.set_value(SETTING, ids)
	else:
		_seen = ids
