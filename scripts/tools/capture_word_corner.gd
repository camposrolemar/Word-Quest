extends Node
## DIAGNOSTIC TOOL - captures the real Session 1 HOME / Word Corner flow from the live window.
##
## Not part of the game. It opens the shipped scenes, presses the shipped controls and
## reads the framebuffer back, so every PNG is exactly what a player sees at that size.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_word_corner.tscn -- --name=AWD
##
## Output: <project>-review/build/screenshots/session_1_home/

const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const LESSON_SCENE: String = "res://scenes/ui/WordCornerActivity.tscn"
const WORDS: Array[String] = ["the", "a", "to", "is", "it"]

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home"
var _save: TestSaveGuard = null
var _lesson: Control = null
var _hub: Control = null
var _player_name: String = "AWD"
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_word_corner")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--name="):
			_player_name = argument.substr(7).strip_edges()
	if _player_name.is_empty():
		_player_name = "AWD"
	get_tree().root.get_viewport().gui_disable_input = true

	GameState.reset_progress()
	GameState.set_profile(_player_name, "boy")
	await get_tree().process_frame

	# 1. Hub with the four activity cards.
	_hub = (load(HUB_SCENE) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_hub)
	await _settle(24)
	await _shot("session1_home_activities_%s" % _player_name)
	_hub.queue_free()
	_hub = null
	await _settle(3)

	# 2. Lesson initial state.
	_lesson = (load(LESSON_SCENE) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_lesson)
	await _settle(24)
	await _shot("word_corner_%s_initial" % _player_name)

	# 3. Tap each word card and capture explored progress.
	for i: int in WORDS.size():
		var word: String = WORDS[i]
		_tap_card(word)
		await _settle(6)
		await _shot("word_corner_%s_word_%d_%s" % [_player_name, i + 1, word])

	# 4. Sentence stage should be visible after 5th word.
	await _settle(8)
	await _shot("word_corner_%s_sentence_stage" % _player_name)

	# 5. Tap sentence targets and a non-target for feedback.
	_tap_sentence_word("cat")
	await _settle(6)
	await _shot("word_corner_%s_sentence_wrong" % _player_name)
	await _settle(20)  # allow wrong-feedback reset

	for target_word: String in ["The", "is", "a"]:
		_tap_sentence_word(target_word)
		await _settle(6)
		await _shot("word_corner_%s_sentence_found_%s" % [_player_name, target_word.to_lower()])

	# 6. Completion state.
	await _settle(8)
	await _shot("word_corner_%s_completed" % _player_name)

	# 7. HOME follows the real SceneRouter path.
	SceneRouter.set_return_host(self, Callable(self, "_show_hub_from_home"))
	var home: Button = _lesson.find_child("HomeButton", true, false) as Button
	if home != null:
		home.pressed.emit()
	await _settle(20)
	await _shot("session1_home_after_home_%s" % _player_name)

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


func _tap_sentence_word(token_text: String) -> void:
	if _lesson == null:
		return
	var want: String = token_text.strip_edges().to_lower()
	var row: Node = _lesson.find_child("SentenceRow", true, false)
	if row == null:
		push_warning("capture: SentenceRow missing")
		return
	for child: Node in row.get_children():
		if not (child is Button):
			continue
		var btn: Button = child as Button
		var cleaned: String = btn.text.strip_edges().to_lower().replace(".", "").replace(",", "").replace("!", "").replace("?", "")
		if cleaned == want:
			btn.pressed.emit()
			return
	push_warning("capture: sentence word '%s' missing" % token_text)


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
