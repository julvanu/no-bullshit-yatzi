class_name SettingBinding
extends RefCounted
## Shared plumbing for the setting rows ([SettingSlider], [SettingToggle], [SettingOption]).
## A row binds to the `Settings` autoload in `_ready`, or to an instance injected before
## (tests) or after (via the row's `bind()`, as [SettingsPanel] does).


## Binds [param row] to [param injected], or else to the `Settings` autoload if it exists.
static func bind_on_ready(row: Node, injected: SettingsService) -> void:
	var target := injected
	if target == null:
		target = row.get_node_or_null(^"/root/Settings") as SettingsService
	if target != null:
		row.call(&"bind", target)


## Moves the [signal SettingsService.changed] connection from [param old] to [param new].
static func rebind(old: SettingsService, new: SettingsService, handler: Callable) -> void:
	if old != null and old.changed.is_connected(handler):
		old.changed.disconnect(handler)
	if new != null and not new.changed.is_connected(handler):
		new.changed.connect(handler)
