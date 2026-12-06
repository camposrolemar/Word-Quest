extends Node
## DIAGNOSTIC TOOL - captures real Session 2 ROAD Activity 3 states from a live window.
## Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 --windowed \
##   scenes/tools/capture_safe_road_simulate.tscn [-- --out=<dir>]

const SCREEN: String = "res://scenes/ui/SafeRoadSimulate.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/road_simulate"
var _save: TestSaveGuard = null
var _screen: Control = null
var _hub: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_safe_road_simulate")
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
	await _settle(18)
	await _shot("01_discussion")

	_press("DiscussionContinueButton")
	await _settle(5)
	await _shot("02_instructions")
	_press("StartButton")
	await _settle(5)
	await _shot("03_part1_item1_initial")

	_press("Choice_can")
	await _settle(5)
	await _shot("04_part1_incorrect")
	_press("Choice_we")
	await _settle(5)
	await _shot("05_part1_correct")

	_state("part1", 4)
	await _settle(5)
	await _shot("06_part1_mid")
	_state("part1", 9)
	await _settle(5)
	_press("Choice_help")
	await _settle(5)
	await _shot("07_part1_item10")
	_press("NextButton")
	await _settle(6)
	await _shot("08_part_transition")

	_press("ContinuePart2Button")
	await _settle(6)
	await _shot("09_part2_item11_initial")
	_press("Choice_can")
	await _settle(5)
	await _shot("10_part2_incorrect")
	_press("Choice_we")
	await _settle(5)
	await _shot("11_part2_correct")

	_state("part2", 14)
	await _settle(5)
	_press("Choice_said")
	await _settle(5)
	await _shot("12_part2_mid")
	_state("part2", 19)
	await _settle(5)
	_press("Choice_help")
	await _settle(5)
	await _shot("13_part2_item20")
	_press("NextButton")
	await _settle(8)
	await _shot("14_completion")

	_hub = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	_hub.set("entry_location", "road")
	get_tree().root.add_child(_hub)
	await _settle(16)
	await _shot("15_road_hub_return")

	print("CAPTURE DONE - %d screenshot(s)" % _shots)
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _state(phase: String, index: int) -> void:
	_screen.set("phase", phase)
	_screen.set("item_index", index)
	_screen.set("answered", false)
	_screen.call("_rebuild")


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
