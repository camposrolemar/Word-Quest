extends Node
## DIAGNOSTIC TOOL - captures the real Session 2 ROAD Activity 4 PLAY states from a live window.
## Run: Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 --windowed \
##          res://scenes/tools/capture_safe_road_play.tscn \
##          -- --test-save-dir=user://__test_saves__/capture_safe_road_play/local [--out=<dir>]
## Save isolation is mandatory: without the argument the run is write-locked.
##
## The capture plays the activity for real: every item must be answered correctly before
## NEXT is available, so the completion screenshot uses the same authoritative per-item
## result data as the shipped game.

const SCREEN: String = "res://scenes/ui/SafeRoadPlay.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_2_road_play"
var _save: TestSaveGuard = null
var _screen: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_safe_road_play")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out_dir = ReviewPaths.build_screenshots() + "/" + argument.substr(6)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	if not GameState.unlocked_locations.has("road"):
		GameState.unlocked_locations.append("road")
	await get_tree().process_frame

	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(45)
	await _shot("01_introduction")

	_press("StartButton")
	await _settle(8)
	await _shot("02_part1_initial")
	# Item 1 asks for "we": a wrong sign first, then the correct one.
	_press("Choice_can")
	await _settle(6)
	await _shot("03_part1_incorrect")
	_press("Choice_we")
	await _settle(6)
	await _shot("04_part1_correct")

	# Finish Part 1 honestly, one answered item at a time.
	var mid_part1_shot: bool = false
	while str(_screen.get("phase")) == "part1":
		_next()
		if str(_screen.get("phase")) == "part1":
			if int(_screen.get("item_index")) == 4 and not mid_part1_shot:
				mid_part1_shot = true
				await _settle(6)
				await _shot("05_part1_mid_item5")
			_answer_current()
	await _settle(6)
	await _shot("06_part2_initial")
	# Item 11 asks for "we": a wrong word card first, then the correct one.
	_press("Choice_help")
	await _settle(6)
	await _shot("07_part2_incorrect")
	_press("Choice_we")
	await _settle(6)
	await _shot("08_part2_correct")

	var mid_part2_shot: bool = false
	while not bool(_screen.get("completed")):
		_next()
		if not bool(_screen.get("completed")):
			if int(_screen.get("item_index")) == 14 and not mid_part2_shot:
				mid_part2_shot = true
				await _settle(6)
				await _shot("09_part2_mid_item15")
			_answer_current()
	await _settle(8)
	await _shot("10_completion")

	_press("ReviewWordsButton")
	await _settle(8)
	await _shot("11_review")

	print("CAPTURE DONE - %d screenshot(s)" % _shots)
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _press(name: String) -> void:
	if _screen == null:
		return
	var button: Button = _screen.find_child(name, true, false) as Button
	if button == null:
		push_warning("capture: control '%s' missing" % name)
		return
	button.pressed.emit()


func _answer_current() -> void:
	var target: String = str(_screen.call("_target"))
	_press("Choice_%s" % target)


func _next() -> void:
	var next: Button = _screen.find_child("NextButton", true, false) as Button
	if next == null or not next.visible or next.disabled:
		push_warning("capture: NEXT was not available")
		return
	next.pressed.emit()
	await _settle(4)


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
