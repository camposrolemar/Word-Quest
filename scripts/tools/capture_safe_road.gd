extends Node
## DIAGNOSTIC TOOL - captures the real Session 2 ROAD Activity 1 states from a live window.
## Run: Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 --windowed \
##          scenes/tools/capture_safe_road.tscn

const SCREEN: String = "res://scenes/ui/SafeRoadWordTrail.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_2_road_learn"
var _save: TestSaveGuard = null
var _screen: Control = null
var _hub: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_safe_road")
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

	_show_hub()
	await _settle(16)
	await _shot("00_road_hub_four_cards")
	_hub.queue_free()
	_hub = null
	await get_tree().process_frame

	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(20)
	await _shot("01_introduction")

	_start()
	await _shot("02_signpost_trail")
	for index: int in 2:
		var sign: Button = _screen.find_child("Signpost_%s" % TARGETS[index], true, false) as Button
		if sign != null:
			sign.pressed.emit()
		await _settle(4)
	await _shot("02b_practice_partial")
	for index: int in range(2, TARGETS.size()):
		var sign: Button = _screen.find_child("Signpost_%s" % TARGETS[index], true, false) as Button
		if sign != null:
			sign.pressed.emit()
		await _settle(4)
	await _shot("02c_practice_complete_continue")
	var continue_button: Button = _screen.find_child("ContinueButton", true, false) as Button
	if continue_button != null:
		continue_button.pressed.emit()
		await _settle(6)

	_screen.set("phase", "part1")
	_screen.set("part1_score", 0)
	_screen.set("score", 0)
	_screen.call("_rebuild")
	await _settle(6)
	await _shot("03_part1_initial")
	_press("Choice_can")
	await _settle(6)
	await _shot("04_part1_incorrect")
	_press("Choice_we")
	await _settle(6)
	await _shot("05_part1_correct")

	_screen.set("phase", "part2")
	_screen.set("item_index", 0)
	_screen.set("part2_score", 0)
	_screen.set("score", 0)
	_screen.set("answered", false)
	(screen_missed()).clear()
	_screen.call("_rebuild")
	await _settle(6)
	await _shot("06_part2_initial")
	_press("Signpost_said")
	await _settle(6)
	await _shot("07_part2_incorrect")
	_press("Signpost_we")
	await _settle(6)
	await _shot("08_part2_correct")

	_screen.set("part1_score", 10)
	_screen.set("part2_score", 10)
	_screen.set("score", 20)
	_screen.set("item_index", 9)
	_screen.call("_finish")
	await _settle(8)
	await _shot("09_completion")

	_show_hub()
	await _settle(16)
	await _shot("10_road_hub_after_completion")

	print("CAPTURE DONE - %d screenshot(s)" % _shots)
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _show_hub() -> void:
	_hub = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	_hub.set("entry_location", "road")
	get_tree().root.add_child(_hub)


func screen_missed() -> Array:
	return _screen.get("missed") as Array


func _start() -> void:
	_press("StartButton")
	await _settle(6)


func _press(name: String) -> void:
	if _screen == null:
		return
	var button: Button = _screen.find_child(name, true, false) as Button
	if button == null:
		push_warning("capture: control '%s' missing" % name)
		return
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
