class_name SettingsScreen
extends ScreenBase
## Full-screen settings, opened from the main menu. Back returns to the previous screen.

@onready var _back_button: Button = %BackButton


func _ready() -> void:
	super()
	_back_button.pressed.connect(request_back)
