extends Control
## Settings: player name, character, and sound.
##
## Sound toggles genuinely drive AudioManager, so they change real behaviour. The
## notification row is deliberately shown disabled with an explanation rather than faked,
## because the project has no notification implementation.

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const ROSTER: Array = [
	{"id": "ana", "name": "Ana"},
	{"id": "bino", "name": "Bino"},
	{"id": "carlo", "name": "Carlo"},
	{"id": "daisy", "name": "Daisy"},
]


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.sky_backdrop())

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(16)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(16)))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(10)))
	margin.add_child(column)

	# Only the three sections scroll; the actions stay pinned to the bottom. Scrolling the
	# whole column (as this used to) pushed TITLE SCREEN and BACK TO MAP below the fold,
	# so the screen appeared to have no way out even at 1280x720.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var inner: VBoxContainer = VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", int(UIKit.px(10)))
	scroll.add_child(inner)

	inner.add_child(UIKit.title_label("SETTINGS", 34))

	# --- player ------------------------------------------------------------
	var profile_card: PanelContainer = UIKit.padded_card(32.0, 26.0)
	inner.add_child(profile_card)
	var profile: VBoxContainer = VBoxContainer.new()
	profile.add_theme_constant_override("separation", int(UIKit.px(7)))
	profile_card.add_child(profile)
	var profile_title: Label = UIKit.title_label("Player", 22, UITheme.COLOR_TEXT_DARK)
	profile_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	profile.add_child(profile_title)

	var name_input: LineEdit = LineEdit.new()
	name_input.text = GameState.player_name
	name_input.placeholder_text = "Your name"
	name_input.max_length = 16
	name_input.custom_minimum_size = Vector2(UIKit.px(300.0), UIKit.px(_min_touch_height()))
	name_input.add_theme_font_size_override("font_size", UIKit.sfont(22))
	profile.add_child(name_input)

	var character_row: HBoxContainer = HBoxContainer.new()
	character_row.add_theme_constant_override("separation", int(UIKit.px(8)))
	profile.add_child(character_row)
	var chosen: String = GameState.character_id if GameState.character_id != "" else "ana"
	for entry: Dictionary in ROSTER:
		var id: String = str(entry["id"])
		var option: Button = UIKit.button(str(entry["name"]), id == chosen, Vector2(140, 82), 19)
		option.pressed.connect(_on_character_pressed.bind(id, name_input))
		character_row.add_child(option)

	var save_profile: Button = UIKit.button("SAVE PLAYER", true, Vector2(230, 82), 20)
	save_profile.pressed.connect(func() -> void: _save_profile(name_input.text, chosen))
	profile.add_child(save_profile)

	# --- sound -------------------------------------------------------------
	var sound_card: PanelContainer = UIKit.padded_card(32.0, 26.0)
	inner.add_child(sound_card)
	var sound: VBoxContainer = VBoxContainer.new()
	sound.add_theme_constant_override("separation", int(UIKit.px(7)))
	sound_card.add_child(sound)
	var sound_title: Label = UIKit.title_label("Sound", 22, UITheme.COLOR_TEXT_DARK)
	sound_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sound.add_child(sound_title)

	var mute_row: CheckBox = CheckBox.new()
	mute_row.text = "Mute all sound"
	mute_row.button_pressed = AudioManager.is_muted()
	mute_row.custom_minimum_size = Vector2(UIKit.px(280.0), UIKit.px(_min_touch_height()))
	mute_row.add_theme_font_size_override("font_size", UIKit.sfont(21))
	# The default CheckBox font colour is the theme's muted cream, which is near
	# invisible on a parchment card.
	for colour_state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		mute_row.add_theme_color_override(colour_state, UITheme.COLOR_TEXT_DARK)
	mute_row.add_theme_color_override("font_disabled_color", UITheme.COLOR_DISABLED)
	# Transparent box so the parchment card shows through rather than a dark engine
	# default rectangle. PressFeedback supplies the hover, pressed and focus rings, and
	# the tick itself carries the on/off state.
	_style_checkbox_surface(mute_row)
	PressFeedback.attach(mute_row)
	mute_row.toggled.connect(func(on: bool) -> void: AudioManager.set_muted(on))
	sound.add_child(mute_row)

	var volume_row: HBoxContainer = HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", int(UIKit.px(10)))
	sound.add_child(volume_row)
	var volume_caption: Label = UIKit.body_label("Music volume:", 18, true)
	volume_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	volume_row.add_child(volume_caption)
	var slider: HSlider = HSlider.new()
	slider.min_value = -40.0
	slider.max_value = 6.0
	slider.value = 0.0
	slider.custom_minimum_size = Vector2(UIKit.px(300.0), UIKit.px(_min_touch_height()))
	# A visible gold ring when the slider has keyboard focus, matching every button's
	# focus affordance. The slider's own grabber already signals drag state.
	var slider_focus: StyleBoxFlat = StyleBoxFlat.new()
	slider_focus.bg_color = Color(0, 0, 0, 0)
	slider_focus.set_border_width_all(5)
	slider_focus.border_color = UITheme.COLOR_GOLD_STAR
	slider_focus.set_corner_radius_all(12)
	slider.add_theme_stylebox_override("focus", slider_focus)
	slider.value_changed.connect(func(db: float) -> void: AudioManager.set_music_volume_db(db))
	volume_row.add_child(slider)
	sound.add_child(UIKit.body_label("No sound files ship with the project yet, so this controls the audio buses only.", 15, true))

	# --- notifications: shown honestly as unavailable ----------------------
	var notify_card: PanelContainer = UIKit.padded_card(32.0, 22.0)
	inner.add_child(notify_card)
	var notify: HBoxContainer = HBoxContainer.new()
	notify.add_theme_constant_override("separation", int(UIKit.px(12)))
	notify_card.add_child(notify)
	var notify_toggle: CheckBox = CheckBox.new()
	notify_toggle.text = "Reminders"
	notify_toggle.disabled = true
	notify_toggle.custom_minimum_size = Vector2(UIKit.px(220.0), UIKit.px(_min_touch_height()))
	notify_toggle.add_theme_font_size_override("font_size", UIKit.sfont(21))
	for colour_state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		notify_toggle.add_theme_color_override(colour_state, UITheme.COLOR_TEXT_DARK)
	notify_toggle.add_theme_color_override("font_disabled_color", UITheme.COLOR_DISABLED)
	_style_checkbox_surface(notify_toggle)
	# No PressFeedback on the disabled toggle: a ring that can never be earned by a tap
	# would imply the control works, and the note beside it already says it does not.
	notify.add_child(notify_toggle)
	var notify_note: Label = UIKit.body_label("Not available - this build has no notification system.", 16, true)
	notify_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notify_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notify_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notify.add_child(notify_note)

	# --- actions, pinned below the scrolling sections ------------------------
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(UIKit.px(12)))
	column.add_child(buttons)
	var title_button: Button = UIKit.button("TITLE SCREEN", false, Vector2(220, 80), 19)
	title_button.pressed.connect(func() -> void: SceneRouter.goto_scene(TITLE_SCENE))
	buttons.add_child(title_button)
	var map_button: Button = UIKit.button("BACK TO MAP", true, Vector2(220, 80), 20)
	map_button.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(map_button)


## Minimum touch height, scaled, so settings controls stay child-friendly.
func _min_touch_height() -> float:
	return UIKit.MIN_TOUCH.y


## Clears the CheckBox's own surface so the parchment card behind it shows through.
##
## The engine default CheckBox paints a dark rounded rectangle around the tick and label,
## which reads as a foreign control dropped onto the storybook card. With a transparent
## normal stylebox the tick and the dark label are the only marks, and PressFeedback adds
## the hover, pressed and focus rings that the rectangle used to imply.
func _style_checkbox_surface(box: CheckBox) -> void:
	var blank: StyleBoxFlat = StyleBoxFlat.new()
	blank.bg_color = Color(0, 0, 0, 0)
	blank.set_border_width_all(0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		box.add_theme_stylebox_override(state, blank.duplicate())
	box.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _on_character_pressed(character_id: String, name_input: LineEdit) -> void:
	# Remember the pending choice; it is written when SAVE PLAYER is pressed so typing a
	# name is never silently discarded.
	GameState.character_id = character_id
	GameState.profile_changed.emit()
	if not GameState.player_name.is_empty():
		var fallback: String = name_input.text if not name_input.text.strip_edges().is_empty() else GameState.player_name
		GameState.set_profile(fallback, character_id)


func _save_profile(name_text: String, character_id: String) -> void:
	if GameState.set_profile(name_text, character_id):
		_toast("Player saved.")
	else:
		_toast("Please type a name first.")


func _toast(message: String) -> void:
	var toast: Label = UIKit.body_label(message, 19)
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_left = -UIKit.px(260.0)
	toast.offset_right = UIKit.px(260.0)
	toast.offset_top = -UIKit.px(120.0)
	toast.offset_bottom = -UIKit.px(84.0)
	add_child(toast)
	await get_tree().create_timer(2.0).timeout
	toast.queue_free()
