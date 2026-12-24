class_name DesignTokens
extends Resource
## Design tokens: the single source of the app's look. Edit ui/theme/design_tokens.tres (dark mode)
## and design_tokens_light.tres (dark mode off) in the inspector or as text, then run
## `tools/build_theme.sh` to regenerate theme.tres and theme_light.tres. The defaults below are the
## dark look, so the light tokens only list what differs.
## Sizes are in pixels of the 1080x1920 base viewport (about 2.6 px per dp on a typical phone).

@export_group("Colors")
@export var color_background := Color("121c4a")
@export var color_surface := Color("1b2963")
@export var color_surface_raised := Color("2a3b85")
@export var color_primary := Color("f7c948")
@export var color_on_primary := Color("14245f")
@export var color_text := Color("fffdf6")
@export var color_text_muted := Color("b4c0ee")
@export var color_outline := Color(1, 1, 1, 0.12)
@export var color_dim := Color(0, 0, 0, 0.6)
## Frame and arrow around what a first-time guide points at.
@export var color_guide := Color("f7a8c4")

@export_group("Typography")
@export var font: FontFile = preload("res://ui/theme/fonts/familjen/FamiljenGrotesk.ttf")
## Titles, headings and buttons.
@export var font_display: FontFile = preload("res://ui/theme/fonts/gasoek/GasoekOne-Latin.ttf")
@export var font_weight_regular := 500
@export var font_weight_bold := 680
@export var font_size_small := 32
@export var font_size_body := 40
@export var font_size_button := 44
@export var font_size_heading := 60
@export var font_size_title := 96

@export_group("Shape and spacing")
@export var corner_radius := 10
@export var spacing := 32
@export var screen_margin := 64
## Minimum height of touch targets (48 dp ≈ 128 px).
@export var touch_target := 128
@export var button_padding_h := 48
