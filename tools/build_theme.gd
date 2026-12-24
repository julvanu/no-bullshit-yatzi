extends SceneTree
## Regenerates the themes in ui/theme/ from their design tokens. Run via tools/build_theme.sh.

## Tokens → theme.
const THEMES: Dictionary[String, String] = {
	"res://ui/theme/design_tokens.tres": "res://ui/theme/theme.tres",
	"res://ui/theme/design_tokens_light.tres": "res://ui/theme/theme_light.tres",
}


func _init() -> void:
	for tokens_path in THEMES:
		var tokens := load(tokens_path) as DesignTokens
		if tokens == null:
			printerr("BUILD_THEME_FAIL: cannot load %s" % tokens_path)
			quit(1)
			return
		var error := ResourceSaver.save(ThemeBuilder.build(tokens), THEMES[tokens_path])
		if error != OK:
			printerr("BUILD_THEME_FAIL: %s (%s)" % [THEMES[tokens_path], error_string(error)])
			quit(1)
			return
	print("BUILD_THEME_OK")
	quit(0)
