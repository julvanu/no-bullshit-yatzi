class_name CreditsScreen
extends ScreenBase
## Credits and license notices. Godot's MIT license and the font's license must ship with the
## game; the full third-party license texts are shown on demand.
## A game puts its own credits into the CREDITS_GAME translation (or [member game_credits]).

## Text of the game's own credits; a translation key works.
@export_multiline var game_credits := "CREDITS_GAME"

@onready var _game_credits_label: Label = %GameCredits
@onready var _godot_license: Label = %GodotLicense
@onready var _font_license: Label = %FontLicense
@onready var _third_party: Label = %ThirdParty
@onready var _licenses_button: Button = %LicensesButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	super()
	_game_credits_label.text = game_credits
	_godot_license.text = unwrap(Engine.get_license_text())
	_font_license.text = (
		"Gasoek One, © 2022 The Gasoek Project Authors (https://github.com/JAMO-TYPEFACE/Gasoek).\n"
		+ "Familjen Grotesk, © 2021 The Familjen Grotesk Project Authors"
		+ " (https://github.com/Familjen-Sthlm/Familjen-Grotesk).\n"
		+ "Covered By Your Grace, © 2010 Kimberly Geswein (kimberlygeswein.com).\n"
		+ "SIL Open Font License 1.1"
	)
	_third_party.text = third_party_summary()
	_licenses_button.pressed.connect(_show_full_licenses)
	_back_button.pressed.connect(request_back)


## One line per third-party component bundled with the engine: name, copyright and license.
static func third_party_summary() -> String:
	var lines := PackedStringArray()
	for component: Dictionary in Engine.get_copyright_info():
		var parts: Array = component.get("parts", [])
		for part: Dictionary in parts:
			var copyright: PackedStringArray = part.get("copyright", PackedStringArray())
			lines.append(
				"%s: © %s (%s)" % [component.get("name"), ", ".join(copyright), part.get("license")]
			)
	return "\n".join(lines)


## The full text of every license used by the engine's third-party components.
static func full_license_texts() -> String:
	var texts := PackedStringArray()
	var licenses := Engine.get_license_info()
	for license_name: String in licenses:
		texts.append("%s\n\n%s" % [license_name, unwrap(str(licenses[license_name]))])
	return "\n\n――――――――\n\n".join(texts)


## Joins hard-wrapped lines so the label can wrap the text to the screen width. Blank lines
## (paragraph breaks) stay.
static func unwrap(text: String) -> String:
	var paragraphs := text.strip_edges().split("\n\n")
	for i in paragraphs.size():
		paragraphs[i] = " ".join(paragraphs[i].split("\n")).strip_edges()
	return "\n\n".join(paragraphs)


func _show_full_licenses() -> void:
	_licenses_button.visible = false
	_third_party.text += "\n\n" + full_license_texts()
