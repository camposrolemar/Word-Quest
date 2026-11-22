extends Control
## Settings: player name, character, and sound.
##
## Sound toggles genuinely drive AudioManager, so they change real behaviour. The
## notification row is deliberately shown disabled with an explanation rather than faked,
## because the project has no notification implementation.

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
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
	margin.add_theme_constant_override("margin_top", int(UIKit.px(0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(0)))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(2)))
	margin.add_child(column)

	# Only the three sections scroll; the actions stay pinned to the bottom. Scrolling the
	# whole column (as this used to) pushed TITLE SCREEN and BACK TO MAP below the fold,
	# so the screen appeared to have no way out even at 1280x720.
	#
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# SHOW_ALWAYS, not the AUTO default. The content is still taller than the viewport even
	# after compacting (782px against 541px at 1280x720, 530 against 361 at 854x480), so a
	# bar that only appears on hover gave no hint that Reminders continues below the fold.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	# The carved scrollbar, matching My Progress, In Progress and Credits.
	UIKit.style_scrollbar(scroll)
	column.add_child(scroll)

	var inner: VBoxContainer = VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", int(UIKit.px(2)))
	scroll.add_child(inner)

	inner.add_child(UIKit.display_label("SETTINGS", 34))

	# --- player ------------------------------------------------------------
	# 44 on BOTH axes. The vertical figure was measured against the painted contour the old
	# parchment texture drew (column by column on a real render at dx 23..27), with room left
	# for the descenders a Label draws below its own box. The horizontal figure was 32, which
	# cleared that contour by only 4px -- roughly one glyph side-bearing -- and that is why
	# the section labels sat hard against the side borders. 44 matches Credits and leaves ~16px.
	var profile_card: PanelContainer = UIKit.padded_card(44.0, 44.0)
	inner.add_child(profile_card)
	var profile: VBoxContainer = VBoxContainer.new()
	profile.add_theme_constant_override("separation", int(UIKit.px(4)))
	profile_card.add_child(profile)
	var profile_title: Label = UIKit.display_label("PLAYER NAME", 22, UITheme.COLOR_TEXT_DARK)
	profile_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	profile.add_child(profile_title)

	# Name field and SAVE PLAYER share one 88px row instead of stacking. Both keep their
	# full 88x88 minimum; they only stop paying for a second row of vertical space, which is
	# what this screen needs -- the three cards were about 1.5x the viewport.
	# Current valid choice, used only for the initial button emphasis.
	var chosen: String = CharacterProfiles.normalize_id(GameState.character_id)

	var identity_row: HBoxContainer = HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", int(UIKit.px(6)))
	profile.add_child(identity_row)

	var name_input: LineEdit = LineEdit.new()
	name_input.text = GameState.player_name
	name_input.placeholder_text = "Your name"
	name_input.max_length = 16
	name_input.custom_minimum_size = Vector2(UIKit.px(300.0), UIKit.px(_min_touch_height()))
	name_input.add_theme_font_size_override("font_size", UIKit.sfont(22))
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_row.add_child(name_input)

	var save_profile: Button = UIKit.button("SAVE NAME", true, Vector2(230, 88), 20)
	# Read the live id rather than the value captured at build time: pressing a character
	# button updates GameState.character_id, and SAVE PLAYER must persist that new choice.
	save_profile.pressed.connect(
		func() -> void: _save_profile(name_input.text, GameState.character_id)
	)
	identity_row.add_child(save_profile)

# character selection row omitted for vertical fit

	# --- sound -------------------------------------------------------------
	var sound_card: PanelContainer = UIKit.padded_card(44.0, 44.0)
	inner.add_child(sound_card)
	var sound: VBoxContainer = VBoxContainer.new()
	sound.add_theme_constant_override("separation", int(UIKit.px(4)))
	sound_card.add_child(sound)
	var sound_title: Label = UIKit.display_label("SOUND", 22, UITheme.COLOR_TEXT_DARK)
	sound_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sound.add_child(sound_title)

	# Mute and volume share one 88px row. Both keep their full minimums; this only stops the
	# card paying for two stacked rows.
	var controls_row: HBoxContainer = HBoxContainer.new()
	controls_row.add_theme_constant_override("separation", int(UIKit.px(16)))
	sound.add_child(controls_row)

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
	# default rectangle, with the project's carved tick in place of the grey square.
	# PressFeedback supplies the hover, pressed and focus rings, and the tick itself
	# carries the on/off state.
	UIKit.style_checkbox(mute_row)
	PressFeedback.attach(mute_row)
	mute_row.toggled.connect(func(on: bool) -> void: AudioManager.set_muted(on))
	controls_row.add_child(mute_row)

	var volume_row: HBoxContainer = HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", int(UIKit.px(10)))
	# EXPAND_FILL so the slider takes whatever width the row has left instead of forcing the
	# card wider than the viewport.
	volume_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_row.add_child(volume_row)
	var volume_caption: Label = UIKit.body_medium_label("Music volume:", 18, true)
	volume_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	volume_row.add_child(volume_caption)
	var slider: HSlider = HSlider.new()
	slider.min_value = -40.0
	slider.max_value = 6.0
	slider.value = AudioManager.get_music_volume_db()
	slider.custom_minimum_size = Vector2(UIKit.px(300.0), UIKit.px(_min_touch_height()))
	ArtLibrary.style_slider(slider)
	var slider_focus: StyleBoxFlat = StyleBoxFlat.new()
	slider_focus.bg_color = Color(0, 0, 0, 0)
	slider_focus.set_border_width_all(5)
	slider_focus.border_color = UITheme.COLOR_GOLD_STAR
	slider_focus.set_corner_radius_all(12)
	slider.add_theme_stylebox_override("focus", slider_focus)

	var volume_percent: Label = UIKit.body_medium_label("100%", 16, true)
	volume_percent.custom_minimum_size = Vector2(UIKit.px(48.0), 0.0)
	volume_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	volume_percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var update_volume_percent: Callable = func(db: float) -> void:
		var pct: int = int(round((db - slider.min_value) / (slider.max_value - slider.min_value) * 100.0))
		pct = clampi(pct, 0, 100)
		volume_percent.text = "%d%%" % pct
		AudioManager.set_music_volume_db(db)
	update_volume_percent.call(slider.value)
	slider.value_changed.connect(update_volume_percent)
	volume_row.add_child(slider)
	volume_row.add_child(volume_percent)

	# --- notifications: shown honestly as unavailable ----------------------
	var notify_card: PanelContainer = UIKit.padded_card(44.0, 44.0)
	column.add_child(notify_card)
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
	UIKit.style_checkbox(notify_toggle)
	# No PressFeedback on the disabled toggle: a ring that can never be earned by a tap
	# would imply the control works, and the note beside it already says it does not.
	notify.add_child(notify_toggle)
	var notify_note: Label = UIKit.body_regular_label("Reminders are not available yet.", 16, true)
	notify_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notify_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# BOTH of these, deliberately. An autowrapping Label reports a minimum width of about
	# 1px, so in an HBox without a minimum it is squeezed and wraps one character per line.
	notify_note.custom_minimum_size = Vector2(UIKit.px(400.0), 0)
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


func _on_character_pressed(character_id: String, name_input: LineEdit) -> void:
	# Remember the pending choice; it is written when SAVE PLAYER is pressed so typing a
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
