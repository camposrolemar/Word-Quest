extends Node
## DIAGNOSTIC TOOL - live visual QA for Session 1 HOME / Activity 1 LEARN (Word Corner).
##
## Not part of the game. Run WINDOWED (headless cannot screenshot), once per
## resolution. It opens the production WordCornerActivity scene in the root
## viewport, taps each word card and speaker through the shipped controls,
## follows the real SceneRouter return-host path for HOME, and reads the
## framebuffer back so every PNG is exactly what a player sees.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_home_word_corner_learn.tscn \
##       -- --name=AWD --character=girl \
##       -- --test-save-dir=user://__test_saves__/capture_home_word_corner_learn/local
## (--character=boy|girl selects the profile; default girl.)
##
## Output: <project>-review/build/screenshots/session_1_home_learn/

const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const LESSON_SCENE: String = "res://scenes/ui/WordCornerActivity.tscn"
const WORDS: Array[String] = ["the", "a", "to", "is", "it"]

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home_learn"
var _save: TestSaveGuard = null
var _lesson: Control = null
var _hub: Control = null
var _player_name: String = "AWD"
var _character_id: String = "girl"
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_home_word_corner_learn")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--name="):
			_player_name = argument.substr(7).strip_edges()
		elif argument.begins_with("--character="):
			_character_id = argument.substr(12).strip_edges().to_lower()
	if _player_name.is_empty():
		_player_name = "AWD"
	if _character_id != "boy" and _character_id != "girl":
		_character_id = "girl"
	get_tree().root.get_viewport().gui_disable_input = true

	GameState.reset_progress()
	GameState.set_profile(_player_name, _character_id)
	await get_tree().process_frame

	# 1. Production LEARN screen, opening state over the live 3D HOME.
	_lesson = (load(LESSON_SCENE) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_lesson)
	await _settle(30)
	await _shot("learn_%s_%s_opening" % [_player_name, _character_id])

	# 2. Each word card selected in turn (cards stay visible throughout).
	for i: int in WORDS.size():
		var word: String = WORDS[i]
		_tap_card(word)
		await _settle(8)
		await _shot("learn_%s_word_%d_%s" % [_player_name, i + 1, word])

	# 3. Speaker replay on a different card than the last tap.
	_tap_speaker("a")
	await _settle(8)
	await _shot("learn_%s_speaker_replay_a" % _player_name)

	# 4. HOME follows the real SceneRouter path back to the hub.
	SceneRouter.set_return_host(self, Callable(self, "_show_hub_from_home"))
	WordCornerActivity.suppress_navigation = false
	var home: Button = _lesson.find_child("HomeButton", true, false) as Button
	if home != null:
		home.pressed.emit()
	await _settle(24)
	await _shot("learn_%s_after_home" % _player_name)

	print("CAPTURE DONE - %d screenshot(s)" % _shots)
	SceneRouter.clear_return_host(self)
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _tap_card(word: String) -> void:
	if _lesson == null:
		return
	var tap: Control = _lesson.find_child("Tap_%s" % word, true, false) as Control
	if tap == null:
		push_warning("capture: tap target for '%s' missing" % word)
		return
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	tap.gui_input.emit(event)


func _tap_speaker(word: String) -> void:
	if _lesson == null:
		return
	var speaker: Button = _lesson.find_child("Speak_%s" % word, true, false) as Button
	if speaker == null:
		push_warning("capture: speaker for '%s' missing" % word)
		return
	speaker.pressed.emit()


func _show_hub_from_home(path: String) -> void:
	if _lesson != null and is_instance_valid(_lesson):
		_lesson.queue_free()
	_lesson = null
	_hub = (load(path) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_hub)


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await _settle(2)
	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("CAPTURE FAILED: no image for %s" % tag)
		return
	var path: String = "%s/%s_%dx%d.png" % [
		_out_dir, tag, image.get_width(), image.get_height()]
	var error: int = image.save_png(path)
	if error == OK:
		_shots += 1
		print("CAPTURE OK   %s" % path)
	else:
		print("CAPTURE FAIL %s  error %d" % [path, error])
