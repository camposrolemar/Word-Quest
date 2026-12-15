extends Node
## DIAGNOSTIC TOOL - captures real Session 2 ROAD Activity 3 states from a live window.
## Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 --windowed \
##   scenes/tools/capture_safe_road_simulate.tscn \
##   [-- --out=<dir> --character=boy|girl --test-save-dir=user://__test_saves__/...]
##
## Drives a true sequential playthrough: combined intro (guided wrong ->
## guided correct unlocks START) -> all 20 items with real correct presses
## -> part transition (with a north-extreme Part 2 avatar-clearance shot)
## -> completion -> hub. Screenshots show true scores.
## NOTE: _press emits `pressed` directly, which bypasses Button.disabled -
## the guided-before-START order below is load-bearing.

const SCREEN: String = "res://scenes/ui/SafeRoadSimulate.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const ANSWERS: Array[String] = [
	"we", "can", "help", "said", "and", "we", "said", "can", "and", "help",
	"we", "can", "help", "and", "said", "we", "and", "said", "can", "help",
]

var _out_dir: String = ReviewPaths.build_screenshots() + "/road_simulate"
var _save: TestSaveGuard = null
var _screen: Control = null
var _hub: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_safe_road_simulate")
	var character: String = "boy"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out_dir = ReviewPaths.build_screenshots() + "/" + argument.substr(6)
		elif argument.begins_with("--character="):
			character = argument.substr(12)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", character)
	if not GameState.unlocked_locations.has("road"):
		GameState.unlocked_locations.append("road")
	await get_tree().process_frame

	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(24)
	await _shot("01_intro_combined")

	# Sentence-then-prompt narration state: READ ALOUD must enter its
	# READING... state speaking the combined utterance (logged, since the
	# prompt shot alone proves nothing visually).
	_press("DiscussionListenButton")
	await _wait_button_text("DiscussionListenButton", "READING...", 900)
	print("CAPTURE narration request=", str(_screen.get("last_audio_request")))
	await _shot("01b_sentence_narration_reading")
	await _wait_demo_idle(900)
	_press("GuidedListenButton")
	await _settle(6)
	print("CAPTURE guided listen request=", str(_screen.get("last_audio_request")))
	await _shot("01c_guided_prompt_listen")
	await _wait_demo_idle(900)

	_press("GuidedWord_can")
	await _settle(6)
	await _shot("02_guided_incorrect")
	_press("GuidedWord_we")
	await _settle(6)
	await _shot("03_guided_correct")
	_press("StartButton")
	await _settle(8)
	await _shot("04_part1_item1_initial")

	_press("Choice_can")
	await _settle(6)
	await _shot("05_part1_incorrect")
	_press("Choice_we")
	await _settle(6)
	await _shot("06_part1_correct")
	_press("NextButton")
	await _settle(6)

	# Items 2-4 answered silently; item 5 (index 4) is the mid-progress shot.
	for index: int in range(1, 4):
		await _answer(index)
	await _settle(6)
	await _shot("07_part1_mid")
	for index: int in range(4, 9):
		await _answer(index)

	# Item 10 (index 9): correct shot, then NEXT into the transition.
	_press("Choice_" + ANSWERS[9])
	await _settle(6)
	await _shot("08_part1_item10_correct")
	_press("NextButton")
	await _settle(8)
	await _shot("09_part_transition")

	_press("ContinuePart2Button")
	await _settle(8)
	await _shot("10_part2_item11_initial")
	# North-extreme route poll: the furthest point the walking group reaches,
	# where avatar-to-choice clearance is thinnest in Part 2.
	await _wait_route_at_least(2.2, 900)
	await _shot("11_part2_north_extreme")

	_press("Choice_can")
	await _settle(6)
	await _shot("12_part2_incorrect")
	_press("Choice_we")
	# Longer settle: decel + learner point hold pose (~0.7s in).
	await _settle(42)
	await _shot("13_part2_correct_pointing")
	_press("NextButton")
	await _settle(6)

	# Items 12-14 answered silently; item 15 (index 14) answered for the shot.
	for index: int in range(11, 14):
		await _answer(index)
	_press("Choice_" + ANSWERS[14])
	await _settle(6)
	await _shot("14_part2_mid_correct")
	_press("NextButton")
	await _settle(6)
	for index: int in range(15, 19):
		await _answer(index)

	# Item 20 (index 19): correct shot, then completion.
	_press("Choice_" + ANSWERS[19])
	await _settle(6)
	await _shot("15_part2_item20_correct")
	_press("NextButton")
	await _settle(10)
	await _shot("16_completion")

	_hub = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	_hub.set("entry_location", "road")
	get_tree().root.add_child(_hub)
	await _settle(20)
	await _shot("17_road_hub_return")

	print("CAPTURE DONE - %d screenshot(s)" % _shots)
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _wait_button_text(node_name: String, text: String, max_frames: int) -> void:
	for frame: int in max_frames:
		await get_tree().process_frame
		var button: Button = _screen.find_child(node_name, true, false) as Button
		if button != null and button.text == text:
			return
	print("CAPTURE WARN: button ", node_name, " never showed '", text, "'")


func _wait_demo_idle(max_frames: int) -> void:
	for frame: int in max_frames:
		await get_tree().process_frame
		if not bool(_screen.get("_demo_reading")):
			return
	print("CAPTURE WARN: demo speaking guard never cleared")


func _answer(index: int) -> void:
	_press("Choice_" + ANSWERS[index])
	await _settle(4)
	_press("NextButton")
	await _settle(4)


func _wait_route_at_least(min_s: float, max_frames: int) -> void:
	var presentation: Object = _screen.get("_presentation") as Object
	for frame: int in max_frames:
		await get_tree().process_frame
		if presentation == null or not is_instance_valid(presentation):
			return
		if float(presentation.call("route_s_now")) >= min_s:
			return


func _press(node_name: String) -> void:
	if _screen == null:
		return
	var button: Button = _screen.find_child(node_name, true, false) as Button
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
