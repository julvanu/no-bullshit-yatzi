extends GdUnitTestSuite
## The helpers for UI built in code keep the template's rules: touch targets, theme variations,
## untranslated data and lists that scroll by finger.


func test_buttons_are_touch_targets_with_a_variation() -> void:
	var b: AppButton = auto_free(UiKit.button("MENU_PLAY", &"PrimaryButton"))
	assert_str(b.text).is_equal("MENU_PLAY")
	assert_str(String(b.theme_type_variation)).is_equal("PrimaryButton")
	assert_vector(b.custom_minimum_size).is_equal(Vector2(128, 128))


func test_labels_for_data_are_not_translated() -> void:
	var data: Label = auto_free(UiKit.label("42", &"", false))
	assert_int(data.auto_translate_mode).is_equal(Node.AUTO_TRANSLATE_MODE_DISABLED)
	var text: Label = auto_free(UiKit.left_label("MENU_PLAY"))
	assert_int(text.auto_translate_mode).is_equal(Node.AUTO_TRANSLATE_MODE_INHERIT)
	assert_int(text.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_LEFT)


func test_pass_touches_lets_a_list_scroll() -> void:
	var card: PanelContainer = auto_free(PanelContainer.new())
	var box := UiKit.column(10)
	card.add_child(box)
	var button := UiKit.button("MENU_PLAY")
	box.add_child(button)
	UiKit.pass_touches(card)
	assert_int(card.mouse_filter).is_equal(Control.MOUSE_FILTER_PASS)
	assert_int(button.mouse_filter).is_equal(Control.MOUSE_FILTER_PASS)
