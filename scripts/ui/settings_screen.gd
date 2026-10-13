extends Control
## Settings: player name, character, and sound.
##
## Sound toggles genuinely drive AudioManager, so they change real behaviour. The
## notification row is deliberately shown as unsupported and disabled rather than faking
## a working switch, because the project has no notification implementation.

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const ROSTER: Array = [
	{"id": "ana", "name": "Ana"},
	{"id": "bino", "name": "Bino"},
	{"id": "carlo", "name": "Carlo"},
	{"id": "daisy", "name": "Daisy"},
]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.rect(Color(0.24, 0.42, 0.30)))
	add_child(UIKit.rect(Color(0.16, 0.24, 0.34, 0.35)))

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	column.add_child(UIKit.title_label("SETTINGS", 52))
	column.add_child(UIKit.hsep())

	# --- player ------------------------------------------------------------
	var profile_card: PanelContainer = UIKit.panel(true)
	column.add_child(profile_card)
	var profile: VBoxContainer = VBoxContainer.new()
	profile.add_theme_constant_override("separation", 8)
	profile_card.add_child(profile)
	profile.add_child(UIKit.body_label("Player", 28, true))

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	profile.add_child(name_row)
	var name_input: LineEdit = LineEdit.new()
	name_input.text = GameState.player_name
	name_input.placeholder_text = "Your name"
	name_input.max_length = 16
	name_input.custom_minimum_size = Vector2(320, UIKit.MIN_TOUCH.y)
	name_input.add_theme_font_size_override("font_size", 24)
	name_row.add_child(name_input)

	var character_row: HBoxContainer = HBoxContainer.new()
	character_row.add_theme_constant_override("separation", 10)
	profile.add_child(character_row)
	character_row.add_child(UIKit.body_label("Character:", 24, true))
	var chosen: String = GameState.character_id if GameState.character_id != "" else "ana"
	for entry: Dictionary in ROSTER:
		var id: String = str(entry["id"])
		var option: Button = UIKit.button(str(entry["name"]), id == chosen, Vector2(150, 88))
		option.pressed.connect(_on_character_pressed.bind(id, name_input))
		character_row.add_child(option)

	var save_profile: Button = UIKit.button("SAVE PLAYER", true, Vector2(240, 88))
	save_profile.pressed.connect(func() -> void: _save_profile(name_input.text, chosen))
	profile.add_child(save_profile)

	# --- sound -------------------------------------------------------------
	var sound_card: PanelContainer = UIKit.panel(true)
	column.add_child(sound_card)
	var sound: VBoxContainer = VBoxContainer.new()
	sound.add_theme_constant_override("separation", 8)
	sound_card.add_child(sound)
	sound.add_child(UIKit.body_label("Sound", 28, true))

	var mute_row: CheckBox = CheckBox.new()
	mute_row.text = "Mute all sound"
	mute_row.button_pressed = AudioManager.is_muted()
	mute_row.custom_minimum_size = Vector2(320, UIKit.MIN_TOUCH.y)
	mute_row.add_theme_font_size_override("font_size", 24)
	mute_row.toggled.connect(func(on: bool) -> void: AudioManager.set_muted(on))
	sound.add_child(mute_row)

	var volume_row: HBoxContainer = HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 12)
	sound.add_child(volume_row)
	volume_row.add_child(UIKit.body_label("Volume:", 24, true))
	var slider: HSlider = HSlider.new()
	slider.min_value = -40.0
	slider.max_value = 6.0
	slider.value = 0.0
	slider.custom_minimum_size = Vector2(340, UIKit.MIN_TOUCH.y)
	slider.value_changed.connect(func(db: float) -> void: AudioManager.set_music_volume_db(db))
	volume_row.add_child(slider)
	sound.add_child(UIKit.body_label("No sound files ship with the project yet, so this controls the buses only.", 18, true))

	# --- notifications: shown honestly as unavailable ----------------------
	var notify_card: PanelContainer = UIKit.panel(true)
	column.add_child(notify_card)
	var notify: HBoxContainer = HBoxContainer.new()
	notify.add_theme_constant_override("separation", 12)
	notify_card.add_child(notify)
	var notify_toggle: CheckBox = CheckBox.new()
	notify_toggle.text = "Reminders"
	notify_toggle.disabled = true
	notify_toggle.custom_minimum_size = Vector2(320, UIKit.MIN_TOUCH.y)
	notify_toggle.add_theme_font_size_override("font_size", 24)
	notify.add_child(notify_toggle)
	notify.add_child(UIKit.body_label("Not available - this build has no notification system.", 20, true))

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	var title_button: Button = UIKit.button("TITLE SCREEN", false, Vector2(240, 88))
	title_button.pressed.connect(func() -> void: SceneRouter.goto_scene(TITLE_SCENE))
	buttons.add_child(title_button)
	var map_button: Button = UIKit.button("BACK TO MAP", true, Vector2(240, 88))
	map_button.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(map_button)


func _on_character_pressed(character_id: String, name_input: LineEdit) -> void:
	if not GameState.character_id.is_empty() or not GameState.player_name.is_empty():
		# Refresh the saved profile when the learner already has one.
		var fallback_name: String = name_input.text if not name_input.text.strip_edges().is_empty() else GameState.player_name
		GameState.set_profile(fallback_name, character_id)
		return
	# Otherwise stash the choice for the next save press without clearing the field.
	GameState.character_id = character_id
	GameState.profile_changed.emit()


func _save_profile(name_text: String, character_id: String) -> void:
	if GameState.set_profile(name_text, character_id):
		_toast("Player saved.")
	else:
		_toast("Please type a name first.")


func _toast(message: String) -> void:
	var toast: Label = UIKit.body_label(message, 24)
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_left = -300.0
	toast.offset_right = 300.0
	toast.offset_top = -150.0
	toast.offset_bottom = -110.0
	add_child(toast)
	await get_tree().create_timer(2.0).timeout
	toast.queue_free()
