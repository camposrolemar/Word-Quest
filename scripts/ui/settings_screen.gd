extends Control
## Settings: the learner's name and the real audio controls.
##
## Every visible control performs its advertised function: the toggles drive
## AudioManager (master mute, sound effects, voice) and the slider sets the music
## volume. There is no placeholder control and no disabled "coming soon" row.
##
## Presentation only. The name is saved through GameState.set_profile() and
## GameState.save_progress(); this screen never touches the save file directly.
##
## Settings is opened from the Player Hub (its main menu), so BACK returns there.
## TitleScreen also opens this screen; see the task report for that entry point.

const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
## The same two playable choices as CharacterSelect. Ranger and Mage are NPCs only, and
## the retired Ana/Bino/Carlo/Daisy roster is no longer offered.
const ROSTER: Array = CharacterProfiles.ROSTER


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.calm_backdrop())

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

	column.add_child(_header())

	# Only this part scrolls; the header stays visible, and there is no bottom bar.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "SettingsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UIKit.style_scrollbar(scroll)
	column.add_child(scroll)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	scroll.add_child(stack)

	stack.add_child(_profile_card())
	stack.add_child(_sound_card())


# =============================================================================
# HEADER
# =============================================================================

## Fixed header: BACK pinned to the upper-left, the title centred on the header
## itself. The button is placed with explicit offsets, so it cannot shift the title.
func _header() -> Control:
	var header: Control = Control.new()
	header.name = "Header"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The button's own height plus 8px above and below: the 10px column gap below
	# then leaves ~18px between BACK and the first card.
	header.custom_minimum_size = Vector2(0.0, UIKit.px(88.0) + UIKit.px(16.0))

	var centre: CenterContainer = CenterContainer.new()
	centre.name = "TitleCentre"
	UIKit.full_rect(centre)
	header.add_child(centre)
	var title: Label = UIKit.display_label("SETTINGS", 48, UITheme.COLOR_TEXT_DARK)
	title.name = "ScreenTitle"
	centre.add_child(title)

	var back: Button = UIKit.button("BACK", false, Vector2(160, 60), 24)
	back.name = "BackButton"
	back.tooltip_text = "Back to the Player Hub"
	back.pressed.connect(_on_back_pressed)
	header.add_child(back)
	var back_size: Vector2 = back.get_combined_minimum_size()
	back.anchor_left = 0.0
	back.anchor_right = 0.0
	back.anchor_top = 0.5
	back.anchor_bottom = 0.5
	back.offset_left = 0.0
	back.offset_right = back_size.x
	back.offset_top = -back_size.y / 2.0
	back.offset_bottom = back_size.y / 2.0
	return header


## Leaves this screen for the Player Hub. The router guard makes a repeated tap a
## no-op instead of a second transition.
func _on_back_pressed() -> void:
	if SceneRouter.is_changing_scene():
		return
	SceneRouter.goto_scene(PLAYER_HUB_SCENE)


# =============================================================================
# PLAYER PROFILE
# =============================================================================

func _profile_card() -> PanelContainer:
	var card: PanelContainer = UIKit.padded_card(22.0, 18.0)
	card.name = "ProfileCard"
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	card.add_child(box)
	box.add_child(_section_header("PLAYER PROFILE"))

	var field_label: Label = UIKit.body_medium_label("Your name", 24, true)
	field_label.name = "NameFieldLabel"
	field_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(field_label)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	box.add_child(row)

	var name_input: LineEdit = LineEdit.new()
	name_input.name = "NameInput"
	name_input.text = GameState.player_name
	name_input.placeholder_text = "Type your name"
	name_input.max_length = 16
	name_input.custom_minimum_size = Vector2(UIKit.px(300.0), UIKit.px(_min_touch_height()))
	name_input.add_theme_font_size_override("font_size", UIKit.sfont(24))
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_input)

	var save_profile: Button = UIKit.button("SAVE NAME", true, Vector2(230, 88), 24)
	save_profile.name = "SaveNameButton"
	# Read the live id rather than the value captured at build time: pressing a character
	# button updates GameState.character_id, and SAVE NAME must persist that new choice.
	save_profile.pressed.connect(
		func() -> void: _save_profile(name_input.text, GameState.character_id)
	)
	row.add_child(save_profile)
	return card


# =============================================================================
# SOUND & VOICE
# =============================================================================

## The three audio controls the AudioManager really supports, plus the music
## volume. Effects and voice are on/off only: their volume setters exist but are
## not exposed here, so no slider is drawn for them.
func _sound_card() -> PanelContainer:
	var card: PanelContainer = UIKit.padded_card(22.0, 18.0)
	card.name = "SoundCard"
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	card.add_child(box)
	box.add_child(_section_header("SOUND & VOICE"))

	box.add_child(_toggle("MuteToggle", "Mute all sound", AudioManager.is_muted(),
		func(on: bool) -> void: AudioManager.set_muted(on)))
	box.add_child(_toggle("SfxToggle", "Sound effects", AudioManager.is_sfx_enabled(),
		func(on: bool) -> void: AudioManager.set_sfx_enabled(on)))
	box.add_child(_toggle("VoiceToggle", "Voice instructions", AudioManager.is_voice_enabled(),
		func(on: bool) -> void: AudioManager.set_voice_enabled(on)))

	box.add_child(_music_row())
	return card


## One real CheckBox in the project's carved style. The tick carries the state.
func _toggle(node_name: String, text: String, initial: bool, on_toggled: Callable) -> CheckBox:
	var box: CheckBox = CheckBox.new()
	box.name = node_name
	box.text = text
	box.button_pressed = initial
	box.custom_minimum_size = Vector2(UIKit.px(280.0), UIKit.px(_min_touch_height()))
	box.add_theme_font_size_override("font_size", UIKit.sfont(24))
	# One dark-brown ink for every live state. `font_hover_pressed_color` is the one that
	# matters most here: a CHECKED checkbox under the pointer draws that state, not
	# `font_hover_color`, and neither the shared theme nor this screen used to set it, so
	# Godot's pale default made the label nearly white on the cream card. Hover feedback
	# still comes from the tick, the press scale and the focus ring, never from the ink.
	for colour_state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		box.add_theme_color_override(colour_state, UITheme.COLOR_TEXT_DARK)
	box.add_theme_color_override("font_disabled_color", UITheme.COLOR_TEXT_MUTED)
	UIKit.style_checkbox(box)
	PressFeedback.attach(box)
	box.toggled.connect(on_toggled)
	return box


## Music volume: the slider sets the real music player volume and the caption shows
## the same 0-100 scale the old screen used.
func _music_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "MusicRow"
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var caption: Label = UIKit.body_medium_label("Music volume", 22, true)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)

	var slider: HSlider = HSlider.new()
	slider.name = "MusicSlider"
	slider.min_value = -40.0
	slider.max_value = 6.0
	slider.value = AudioManager.get_music_volume_db()
	slider.custom_minimum_size = Vector2(UIKit.px(300.0), UIKit.px(_min_touch_height()))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ArtLibrary.style_slider(slider)
	var slider_focus: StyleBoxFlat = StyleBoxFlat.new()
	slider_focus.bg_color = Color(0, 0, 0, 0)
	slider_focus.set_border_width_all(5)
	slider_focus.border_color = UITheme.COLOR_GOLD_STAR
	slider_focus.set_corner_radius_all(12)
	slider.add_theme_stylebox_override("focus", slider_focus)
	row.add_child(slider)

	var volume_percent: Label = UIKit.body_medium_label("100%", 24, true)
	volume_percent.name = "MusicPercent"
	volume_percent.custom_minimum_size = Vector2(UIKit.px(64.0), 0.0)
	volume_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	volume_percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(volume_percent)

	var update_volume_percent: Callable = func(db: float) -> void:
		var pct: int = int(round((db - slider.min_value) / (slider.max_value - slider.min_value) * 100.0))
		pct = clampi(pct, 0, 100)
		volume_percent.text = "%d%%" % pct
		AudioManager.set_music_volume_db(db)
	update_volume_percent.call(slider.value)
	slider.value_changed.connect(update_volume_percent)
	return row


# =============================================================================
# SHARED PIECES
# =============================================================================

## Section heading with a rule beneath, matching the other menu screens.
func _section_header(title_text: String) -> Control:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", int(UIKit.px(6)))

	var label: Label = UIKit.display_label(title_text, 30, UITheme.COLOR_TEXT_DARK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	wrap.add_child(label)

	var rule: ColorRect = ColorRect.new()
	rule.color = UITheme.COLOR_CARD_EDGE
	rule.custom_minimum_size = Vector2(0, UIKit.px(3))
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(rule)
	return wrap


## Minimum touch height, scaled, so settings controls stay child-friendly.
func _min_touch_height() -> float:
	return UIKit.MIN_TOUCH.y


func _on_character_pressed(character_id: String, name_input: LineEdit) -> void:
	# Remember the pending choice; it is written when SAVE NAME is pressed so typing a
	# name is never silently discarded.
	var resolved: String = CharacterProfiles.normalize_id(character_id)
	GameState.character_id = resolved
	GameState.profile_changed.emit()
	if not GameState.player_name.is_empty():
		var fallback: String = name_input.text if not name_input.text.strip_edges().is_empty() else GameState.player_name
		GameState.set_profile(fallback, resolved)


func _save_profile(name_text: String, character_id: String) -> void:
	var resolved: String = CharacterProfiles.normalize_id(character_id)
	if GameState.set_profile(name_text, resolved):
		if not GameState.save_progress():
			_toast("Player updated, but the save file could not be written.")
			return
		_toast("Player saved.")
	else:
		_toast("Please type a name first.")


func _toast(message: String) -> void:
	var toast: Label = UIKit.body_medium_label(message, 19)
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_left = -UIKit.px(260.0)
	toast.offset_right = UIKit.px(260.0)
	toast.offset_top = -UIKit.px(120.0)
	toast.offset_bottom = -UIKit.px(84.0)
	add_child(toast)
	await get_tree().create_timer(2.0).timeout
	toast.queue_free()
