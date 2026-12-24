class_name LogService
extends Node
## Leveled logging. Use the `Log` autoload:
## [codeblock]
## Log.info("Loaded %d levels" % count, &"Levels")
## Log.error("Save failed: %s" % error_string(err), &"SaveGame")
## [/codeblock]
## Debug messages are dropped in release builds unless [member min_level] is lowered.

## Emitted for every message that passes [member min_level] (debug overlay, tests).
signal message_logged(level: Level, text: String)

enum Level { DEBUG, INFO, WARN, ERROR }

const LEVEL_NAMES: PackedStringArray = ["DEBUG", "INFO", "WARN", "ERROR"]

## Messages below this level are ignored.
var min_level: Level = Level.DEBUG if OS.is_debug_build() else Level.INFO
## Also send WARN/ERROR to push_warning/push_error so they show in the debugger.
var forward_to_engine := true


func debug(message: String, context: StringName = &"") -> void:
	_log(Level.DEBUG, message, context)


func info(message: String, context: StringName = &"") -> void:
	_log(Level.INFO, message, context)


func warn(message: String, context: StringName = &"") -> void:
	_log(Level.WARN, message, context)


func error(message: String, context: StringName = &"") -> void:
	_log(Level.ERROR, message, context)


## Formats a log line: `[  12.345] INFO  [Context] message`.
func format_message(level: Level, message: String, context: StringName = &"") -> String:
	var seconds := Time.get_ticks_msec() / 1000.0
	var ctx := "[%s] " % context if context != &"" else ""
	return "[%8.3f] %-5s %s%s" % [seconds, LEVEL_NAMES[level], ctx, message]


func _log(level: Level, message: String, context: StringName) -> void:
	if level < min_level:
		return
	var text := format_message(level, message, context)
	match level:
		Level.ERROR:
			printerr(text)
			if forward_to_engine:
				push_error(text)
		Level.WARN:
			print(text)
			if forward_to_engine:
				push_warning(text)
		_:
			print(text)
	message_logged.emit(level, text)
