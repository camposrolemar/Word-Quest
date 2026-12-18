extends Node
## DIAGNOSTIC TOOL - captures real Session 2 ROAD Activity 2 states from a live window.
## Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 --windowed \
##   scenes/tools/capture_safe_road_explore.tscn \
##   -- --out=<dir> --test-save-dir=user://__test_saves__/capture_safe_road_explore/local
## (windowed on purpose: do NOT add --headless; the isolation arg is mandatory)

const SCREEN: String = "res://scenes/ui/SafeRoadExplore.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/road_explore"
var _save: TestSaveGuard = null
var _screen: Control = null
var _hub: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_safe_road_explore")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out_dir = ReviewPaths.build_screenshots() + "/" + argument.substr(6)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	if not GameState.unlocked_locations.has("road"):
		GameState.unlocked_locations.append("road")
	SafeRoadExplore.suppress_navigation = true
	SafeRoadExplore.fast_audio = true
	await get_tree().process_frame

	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(18)
	await _shot("01_introduction")

	_press("StartButton")
	await _settle(10)
	await _shot("02_part1_initial")
	_press("Choice_can")
	await _settle(10)
	await _shot("03_part1_retry_one_try_left")
	_press("Choice_help")
	await _settle(10)
	await _shot("04_part1_reveal_needs_practice")

	_next()
	await _settle(10)
	_press("Choice_can")
	await _settle(10)
	await _shot("05_part1_second_try_success")

	_screen.set("item_index", 4)
	_screen.call("_reset_item_state")
	_screen.call("_rebuild")
	await _settle(3)
	_press("Choice_and")
	await _settle(10)
	_next()
	await _settle(8)
	await _shot("06_part1_transition")

	_press("ContinuePart2Button")
	await _settle(10)
	await _shot("07_part2_initial_sentence_then_word")
	_press("Choice_can")
	await _settle(10)
	await _shot("08_part2_retry_one_try_left")
	_press("Choice_help")
	await _settle(10)
	await _shot("09_part2_reveal_needs_practice")

	_screen.set("score", 7)
	_screen.set("part1_score", 4)
	_screen.set("part2_score", 3)
	_screen.set("first_attempt_correct", 5)
	var recognized: Array[String] = ["we", "can", "help", "said", "and"]
	var needs: Array[String] = ["we"]
	_screen.set("recognized_words", recognized)
	_screen.set("practiced_words", recognized)
	_screen.set("needs_practice", needs)
	_screen.set("missed", needs)
	_screen.set("item_index", 4)
	_screen.set("phase", "part2")
	_screen.call("_finish")
	await _settle(10)
	await _shot("10_completion")

	_hub = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	_hub.set("entry_location", "road")
	get_tree().root.add_child(_hub)
	await _settle(16)
	await _shot("11_road_hub_after_completion")

	SafeRoadExplore.suppress_navigation = false
	SafeRoadExplore.fast_audio = false
	print("CAPTURE DONE - %d screenshot(s)" % _shots)
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _next() -> void:
	if _screen == null:
		return
	var next: Button = _screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()


func _press(name: String) -> void:
	if _screen == null:
		return
	var button: Button = _screen.find_child(name, true, false) as Button
	if button != null:
		button.pressed.emit()


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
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
