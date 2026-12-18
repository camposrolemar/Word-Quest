extends Node
## TEST-ONLY. Settings: real controls, honest inventory, BACK to the hub.
##
## WHAT THIS PROVES
##   * The screen builds at 1280x720, 960x540 and 800x600 with a fixed header.
##   * BACK sits upper-left, reads exactly "BACK", and the title stays centred.
##   * TITLE SCREEN, BACK TO MAP and the unavailable Reminders row are gone.
##   * The name field saves through GameState and survives reopening.
##   * The mute, sound-effects and voice toggles drive AudioManager, and the
##     music slider sets the real music volume.
##   * BACK returns to PlayerHub, and repeated presses start one transition.
##   * The isolated save digest is unchanged around navigation.
##
## WHAT THIS DOES NOT PROVE
##   Real Android rendering or touch; and audio settings surviving an app restart
##   (AudioManager keeps them in memory only -- there is no save field for them).
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1800 \
##       res://scenes/ui/test_settings_screen_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/settings/local

const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"
const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null
var _count_transitions: bool = false
var _requested_paths: Array[String] = []
var _changed_paths: Array[String] = []


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_settings_screen")
	print("== Settings ==")
	await get_tree().process_frame
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	SceneRouter.scene_change_requested.connect(_on_scene_change_requested)
	SceneRouter.scene_changed.connect(_on_scene_changed)

	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await get_tree().process_frame

	await _test_layout()
	await _test_controls()
	await _test_navigation()
	_report()


# --- A. layout ---------------------------------------------------------------

func _test_layout() -> void:
	print("")
	print("== A. Header, inventory and responsive layout ==")
	for size: Vector2 in [Vector2(1280, 720), Vector2(960, 540), Vector2(800, 600)]:
		var screen: Control = await _build_at(size)
		var tag: String = "%dx%d" % [int(size.x), int(size.y)]
		_check(screen != null, "%s: the screen builds" % tag)
		if screen == null:
			continue

		var header: Control = screen.find_child("Header", true, false) as Control
		var back: Button = screen.find_child("BackButton", true, false) as Button
		var title: Label = screen.find_child("ScreenTitle", true, false) as Label
		var scroll: ScrollContainer = screen.find_child("SettingsScroll", true, false) as ScrollContainer
		var profile: Control = screen.find_child("ProfileCard", true, false) as Control
		_check(back != null and back.is_visible_in_tree(), "%s: BACK is visible" % tag)
		_check(back != null and back.text == "BACK",
			"%s: BACK reads exactly 'BACK' (got '%s')" % [tag, back.text if back != null else "missing"])
		_check(back != null and not back.text.contains("<") and not back.text.contains("‹"),
			"%s: no chevron remains" % tag)
		_check(header != null and back != null and header.is_ancestor_of(back)
				and title != null and header.is_ancestor_of(title),
			"%s: BACK and the title share the fixed header" % tag)
		if header != null and back != null and title != null:
			var header_rect: Rect2 = header.get_global_rect()
			var back_rect: Rect2 = back.get_global_rect()
			var title_rect: Rect2 = title.get_global_rect()
			_check(back_rect.get_center().x < header_rect.get_center().x,
				"%s: BACK sits in the upper-left" % tag)
			_check(header_rect.encloses(back_rect), "%s: BACK is fully inside the header" % tag)
			_check(back_rect.size.y >= 52.0,
				"%s: BACK is comfortably tappable (%.0f px tall)" % [tag, back_rect.size.y])
			_check(absf(title_rect.get_center().x - header_rect.get_center().x) <= 2.0,
				"%s: the title stays centred (drift %.1f px)" % [
					tag, absf(title_rect.get_center().x - header_rect.get_center().x)])
			_check(not back_rect.intersects(title_rect),
				"%s: BACK does not overlap the title" % tag)
		_check(scroll != null and profile != null and scroll.is_ancestor_of(profile),
			"%s: the settings cards live in the scroll area" % tag)
		if scroll != null and profile != null and back != null:
			var gap: float = profile.get_global_rect().position.y - back.get_global_rect().end.y
			_check(gap / maxf(UIKit.scale, 0.01) >= 16.0 - 0.5,
				"%s: %.0f design px between BACK and the first card" % [
					tag, gap / maxf(UIKit.scale, 0.01)])
			_check(profile.get_global_rect().position.y >= header.get_global_rect().end.y - 0.5,
				"%s: the first card starts below the header" % tag)

		# --- the removed controls -------------------------------------------
		_check(_find_button_text(screen, "TITLE SCREEN") == null,
			"%s: the TITLE SCREEN button is gone" % tag)
		_check(_find_button_text(screen, "BACK TO MAP") == null,
			"%s: the BACK TO MAP button is gone" % tag)
		var seen: String = _collect_text(screen)
		_check(not seen.contains("Reminders"),
			"%s: the unavailable Reminders row is gone" % tag)

		# --- the real inventory ---------------------------------------------
		var boxes: Array[Node] = screen.find_children("*", "CheckBox", true, false)
		_check(boxes.size() == 3,
			"%s: exactly three audio toggles (%d)" % [tag, boxes.size()])
		var disabled: int = 0
		var pale_states: int = 0
		var inconsistent: int = 0
		for node: Node in boxes:
			var box: CheckBox = node as CheckBox
			if box.disabled:
				disabled += 1
			var base: Color = box.get_theme_color("font_color")
			for state: String in ["font_color", "font_hover_color", "font_pressed_color",
					"font_hover_pressed_color", "font_focus_color"]:
				var ink: Color = box.get_theme_color(state)
				if ink.get_luminance() >= 0.5:
					pale_states += 1
				if ink != base:
					inconsistent += 1
			if box.get_theme_color("font_disabled_color").get_luminance() >= 0.7:
				pale_states += 1
		_check(disabled == 0, "%s: every toggle is enabled (%d disabled)" % [tag, disabled])
		# The reported defect: a checked, hovered checkbox used the engine's pale
		# `font_hover_pressed_color` and the label nearly vanished on the cream card.
		_check(pale_states == 0,
			"%s: every checkbox state keeps readable dark ink (%d pale)" % [tag, pale_states])
		_check(inconsistent == 0,
			"%s: normal, hover, pressed, hover+pressed and focus share one ink (%d differ)" % [
				tag, inconsistent])
		var sliders: Array[Node] = screen.find_children("*", "HSlider", true, false)
		_check(sliders.size() == 1, "%s: exactly one volume slider (%d)" % [tag, sliders.size()])
		var input: LineEdit = screen.find_child("NameInput", true, false) as LineEdit
		_check(input != null and input.text == GameState.player_name,
			"%s: the name field shows the saved name" % tag)
		_check(screen.find_child("SaveNameButton", true, false) != null,
			"%s: SAVE NAME exists" % tag)

		var cards: Array[Node] = screen.find_children("ProfileCard", "", true, false)
		var sound: Control = screen.find_child("SoundCard", true, false) as Control
		_check(cards.size() == 1 and sound != null, "%s: both settings cards exist" % tag)
		if profile != null and sound != null:
			_check(not profile.get_global_rect().intersects(sound.get_global_rect()),
				"%s: the cards do not overlap" % tag)

		_free_at(screen)


# --- B. real controls --------------------------------------------------------

func _test_controls() -> void:
	print("")
	print("== B. The controls do what they say ==")
	var screen: Control = await _build_at(Vector2(1280, 720))
	_check(screen != null, "the screen builds for the control checks")
	if screen == null:
		return

	var mute: CheckBox = screen.find_child("MuteToggle", true, false) as CheckBox
	var sfx: CheckBox = screen.find_child("SfxToggle", true, false) as CheckBox
	var voice: CheckBox = screen.find_child("VoiceToggle", true, false) as CheckBox
	_check(mute != null and sfx != null and voice != null, "all three toggles exist")

	if mute != null:
		var was_muted: bool = AudioManager.is_muted()
		mute.button_pressed = not was_muted
		_check(AudioManager.is_muted() == not was_muted,
			"the mute toggle changes the real master mute")
		mute.button_pressed = was_muted
	if sfx != null:
		var was_sfx: bool = AudioManager.is_sfx_enabled()
		sfx.button_pressed = not was_sfx
		_check(AudioManager.is_sfx_enabled() == not was_sfx,
			"the sound-effects toggle changes the real SFX state")
		sfx.button_pressed = was_sfx
	if voice != null:
		var was_voice: bool = AudioManager.is_voice_enabled()
		voice.button_pressed = not was_voice
		_check(AudioManager.is_voice_enabled() == not was_voice,
			"the voice toggle changes the real voice state")
		voice.button_pressed = was_voice

	var slider: HSlider = screen.find_child("MusicSlider", true, false) as HSlider
	var percent: Label = screen.find_child("MusicPercent", true, false) as Label
	_check(slider != null and percent != null, "the music slider and its percentage exist")
	if slider != null and percent != null:
		slider.value = -10.0
		_check(is_equal_approx(AudioManager.get_music_volume_db(), -10.0),
			"the slider sets the real music volume (%.1f dB)" % AudioManager.get_music_volume_db())
		var expected: int = int(round((-10.0 - slider.min_value) / (slider.max_value - slider.min_value) * 100.0))
		_check(percent.text == "%d%%" % expected,
			"the percentage follows the slider ('%s')" % percent.text)

	# Reopening reads AudioManager again, so a changed setting is still shown.
	var reopened: Control = await _build_at(Vector2(1280, 720))
	if reopened != null:
		var reopened_voice: CheckBox = reopened.find_child("VoiceToggle", true, false) as CheckBox
		var reopened_slider: HSlider = reopened.find_child("MusicSlider", true, false) as HSlider
		_check(reopened_voice != null and reopened_voice.button_pressed == AudioManager.is_voice_enabled(),
			"reopening shows the current voice setting")
		_check(reopened_slider != null and is_equal_approx(reopened_slider.value, AudioManager.get_music_volume_db()),
			"reopening shows the current music volume")
		_free_at(reopened)

	# --- name save --------------------------------------------------------
	var input: LineEdit = screen.find_child("NameInput", true, false) as LineEdit
	var save_button: Button = screen.find_child("SaveNameButton", true, false) as Button
	_check(input != null and save_button != null, "the name field and SAVE NAME exist")
	if input != null and save_button != null:
		input.text = "TEST Player"
		save_button.pressed.emit()
		await get_tree().process_frame
		_check(GameState.player_name == "TEST Player",
			"SAVE NAME persists the typed name (got '%s')" % GameState.player_name)
		_check(FileAccess.file_exists(str(_save.path)),
			"the name was written to the isolated save only")

	# The save toast outlives this screen for two seconds; let it retire before the
	# screen is freed so the coroutine never resumes on a deleted node.
	var deadline: int = Time.get_ticks_msec() + 2300
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

	var reopened_name: Control = await _build_at(Vector2(1280, 720))
	if reopened_name != null:
		var reopened_input: LineEdit = reopened_name.find_child("NameInput", true, false) as LineEdit
		_check(reopened_input != null and reopened_input.text == "TEST Player",
			"reopening shows the saved name")
		_free_at(reopened_name)

	_free_at(screen)


# --- C. navigation -----------------------------------------------------------

func _test_navigation() -> void:
	print("")
	print("== C. BACK to the Player Hub and save safety ==")
	_check(await _goto(SETTINGS_SCENE), "Settings is the current scene")
	var digest_before: String = _digest()
	var screen: Node = get_tree().current_scene
	var back: Button = screen.find_child("BackButton", true, false) as Button if screen != null else null
	_check(back != null, "BACK exists on the real screen")
	if back == null:
		return

	_begin_transition_count()
	back.pressed.emit()
	back.pressed.emit()
	back.pressed.emit()
	var arrived: bool = await _await_scene(PLAYER_HUB_SCENE)
	var requested: Array[String] = _requested_paths.duplicate()
	var changed: Array[String] = _changed_paths.duplicate()
	_end_transition_count()
	_check(arrived, "BACK returns to the Player Hub")
	_check(SceneRouter.current_scene_path() == PLAYER_HUB_SCENE,
		"the destination is PlayerHub.tscn (got '%s')" % SceneRouter.current_scene_path())
	_check(requested.size() == 1 and requested[0] == PLAYER_HUB_SCENE,
		"three rapid BACK presses started exactly one transition (%d)" % requested.size())
	_check(changed.size() == 1 and changed[0] == PLAYER_HUB_SCENE,
		"the router performed exactly one scene change (%d)" % changed.size())
	_check(not SceneRouter.is_changing_scene(), "the router is idle afterwards")
	var hub: Node = get_tree().current_scene
	_check(hub != null and hub.find_child("DailyTaskButton", true, false) != null,
		"the returned Player Hub is initialized")
	_check(_digest() == digest_before, "the isolated save digest is unchanged by navigation")


# --- helpers -----------------------------------------------------------------

func _build_at(size: Vector2) -> Control:
	UIKit.forced_viewport_size = size
	UIKit.begin(size)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(SETTINGS_SCENE) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	for frame: int in 4:
		await get_tree().process_frame
	return screen


func _free_at(screen: Control) -> void:
	if screen == null:
		return
	var viewport: Node = screen.get_parent()
	if viewport != null:
		viewport.queue_free()
	UIKit.forced_viewport_size = Vector2.ZERO


func _goto(path: String) -> bool:
	if not SceneRouter.goto_scene(path):
		_check(false, "SceneRouter accepted '%s'" % path)
		return false
	var arrived: bool = await _await_scene(path)
	_check(arrived, "scene change to '%s' completed" % path.get_file())
	return arrived


func _await_scene(path: String) -> bool:
	for _frame: int in 1200:
		await get_tree().process_frame
		if not SceneRouter.is_changing_scene() and SceneRouter.current_scene_path() == path:
			for settle: int in 4:
				await get_tree().process_frame
			return true
	return false


func _begin_transition_count() -> void:
	_requested_paths.clear()
	_changed_paths.clear()
	_count_transitions = true


func _end_transition_count() -> void:
	_count_transitions = false


func _on_scene_change_requested(path: String) -> void:
	if _count_transitions:
		_requested_paths.append(path)


func _on_scene_changed(path: String) -> void:
	if _count_transitions:
		_changed_paths.append(path)


func _find_button_text(root: Node, text: String) -> Button:
	if root is Button and (root as Button).text == text:
		return root as Button
	for child: Node in root.get_children():
		var found: Button = _find_button_text(child, text)
		if found != null:
			return found
	return null


func _collect_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.get_children():
		if child is Label:
			out += str((child as Label).text) + "\n"
		elif child is BaseButton:
			out += str((child as BaseButton).text) + "\n"
		out += _collect_text(child)
	return out


func _digest() -> String:
	var path: String = str(_save.path) if _save != null else ""
	if path.is_empty() or not FileAccess.file_exists(path):
		return "absent"
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "unreadable"
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return "%d:%s" % [bytes.size(), context.finish().hex_encode()]


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("   %d check(s), %d failure(s)" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS - Settings shows only real controls and keeps navigation and saves intact.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)
