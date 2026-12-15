extends Node
## DIAGNOSTIC TOOL - live visual QA for Session 1 HOME / Activity 3 SIMULATE.
##
## Not part of the game. Run WINDOWED (headless cannot screenshot), once per
## resolution. Walks the REAL sequence with real button emits: intro ->
## START -> items 1..20 answering correctly (wrong taps framed on items 1
## and 11) -> Part 2 transition -> completion -> BACK TO HOME via the real
## SceneRouter return-host path. Any wedged read-along or failed capture
## exits non-zero; the process staying alive through item 20 is itself the
## Part-2-exit check.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_home_word_corner_simulate.tscn \
##       -- --name=AWD --test-save-dir=user://__test_saves__/capture_home_word_corner_simulate/local
##
## Output: <project>-review/build/screenshots/session_1_home_simulate/

const LESSON_SCENE: String = "res://scenes/ui/WordCornerSimulate.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home_simulate"
var _save: TestSaveGuard = null
var _lesson: Control = null
var _hub: Control = null
var _player_name: String = "AWD"
var _shots: int = 0
var _shot_failures: int = 0
var _items: Array = []


func _ready() -> void:
	_save = TestSaveGuard.new("capture_home_word_corner_simulate")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--name="):
			_player_name = argument.substr(7).strip_edges()
	if _player_name.is_empty():
		_player_name = "AWD"
	get_tree().root.get_viewport().gui_disable_input = true

	GameState.reset_progress()
	GameState.set_profile(_player_name, "girl")
	WordCornerSimulate.highlight_seconds = 0.18
	await get_tree().process_frame

	_lesson = (load(LESSON_SCENE) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_lesson)
	_items = (_lesson.get_script() as GDScript).get_script_constant_map().get("ITEMS", []) as Array
	await _settle(30)
	await _shot("01_intro")

	var scroll: ScrollContainer = _lesson.find_child("PageScroll", true, false) as ScrollContainer
	if scroll != null and scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await _settle(6)
		await _shot("02_intro_bottom")

	_press_named("StartSimulationButton")
	await _settle(8)
	_press_named("Part1StartButton")
	await _settle(14)
	await _shot("03_item1_listening")

	var ok: bool = await _walk_items()
	if not ok:
		push_error("capture: playthrough wedged before completion")
		_finish_capture(1)
		return

	SceneRouter.set_return_host(self, Callable(self, "_show_hub_from_home"))
	WordCornerSimulate.suppress_navigation = false
	_press_named("BackToHub")
	await _settle(24)
	await _shot("15_after_home")
	_finish_capture(0 if _shot_failures == 0 else 1)


func _finish_capture(code: int) -> void:
	print("CAPTURE DONE - %d screenshot(s), %d failure(s), exit %d" % [_shots, _shot_failures, code])
	SceneRouter.clear_return_host(self)
	if not _save.finish() and code == 0:
		code = 1
	get_tree().quit(code)


## Walks items 0..19 organically. Returns false if a follow wedges.
func _walk_items() -> bool:
	for index: int in _items.size():
		var item: Dictionary = _items[index] as Dictionary
		var answer: String = str(item.get("answer", ""))
		if index == 0:
			_press_word(_wrong_token(answer))
			await _settle(8)
			await _shot("04_item1_wrong")
		if index == 10:
			_press_word(_wrong_token(answer))
			await _settle(8)
			await _shot("10_item11_wrong")
		_press_word(answer)
		await _settle(10)
		if index == 0:
			await _shot("05_item1_correct")
		if index == 9:
			await _shot("06_item10_correct_before_readalong")
		if not await _wait_follow_done():
			return false
		if index == 9:
			await _shot("07_item10_next_ready")
		if index == 19:
			await _shot("12_item20_correct")
		_press_named("NextButton")
		await _settle(10)
		if index == 9:
			await _shot("08_part_transition")
			_press_named("ContinueToPart2Button")
			await _settle(14)
			await _shot("09_item11_initial")
		if index == 18:
			await _shot("11_item19")
		if index == 10:
			await _settle(2)
	print("CAPTURE WALK DONE item_index=%s stars=%s completed=%s" % [
		str(_lesson.get("item_index")), str(_lesson.get("stars")), str(_lesson.get("completed"))])
	await _settle(12)
	await _shot("13_completed")
	return bool(_lesson.get("completed"))


func _wrong_token(answer: String) -> String:
	for token: Variant in (_lesson.get("_word_tokens") as Array):
		if str(token).strip_edges().to_lower() != answer.strip_edges().to_lower():
			return str(token)
	return ""


func _press_named(node_name: String) -> void:
	if _lesson == null:
		return
	var button: Button = _lesson.find_child(node_name, true, false) as Button
	if button == null:
		push_warning("capture: button '%s' missing" % node_name)
		_shot_failures += 1
		return
	button.pressed.emit()


func _press_word(word: String) -> void:
	if _lesson == null:
		return
	for node: Node in _lesson.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.name.begins_with("Word_") and button.text.strip_edges().to_lower() == word.to_lower():
			button.pressed.emit()
			return
	push_warning("capture: word button '%s' missing" % word)
	_shot_failures += 1


func _wait_follow_done() -> bool:
	for frame: int in 900:
		await get_tree().process_frame
		if _lesson == null or not is_instance_valid(_lesson):
			return false
		if bool(_lesson.get("read_along_done")):
			return true
	push_error("capture: read-along wedged (follow never completed)")
	return false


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
		_shot_failures += 1
		return
	var path: String = "%s/%s_%dx%d.png" % [
		_out_dir, tag, image.get_width(), image.get_height()]
	var error: int = image.save_png(path)
	if error == OK:
		_shots += 1
		print("CAPTURE OK   %s" % path)
	else:
		_shot_failures += 1
		print("CAPTURE FAIL %s  error %d" % [path, error])
