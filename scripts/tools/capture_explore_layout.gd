extends Node
## Windowed visual-QA capture of the production Explore scene at the current window size.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_explore_layout.tscn -- --test-save-dir=user://__test_saves__/capture_explore/local
##
## Drives the real START / answer / NEXT controls, so every PNG is a state the shipped
## screen can actually reach. Output: <project>-review/build/screenshots/session_1_home/
## explore_flow/.

const SCREEN: String = "res://scenes/ui/WordCornerExplore.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home/explore_flow"
var _guard: TestSaveGuard = null
var _screen: Control = null
var _shots: int = 0


func _ready() -> void:
	_guard = TestSaveGuard.new("capture_explore_layout")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	# Deterministic tier for QA runs: --physical=<window height> and --mobile=0|1
	# drive the same injectable overrides the regression harness uses.
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--physical="):
			WordCornerExplore.test_physical_height = arg.trim_prefix("--physical=").to_float()
		elif arg.begins_with("--mobile="):
			WordCornerExplore.test_mobile_override = (
				1 if arg.trim_prefix("--mobile=") == "1" else 0)
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame
	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	get_tree().root.get_viewport().gui_disable_input = true
	await _settle(10)

	await _shot("01_intro")
	_press("START")
	await _settle(4)
	await _shot("02_item")

	# Wrong answer: no star, retry stays open.
	var wrong: Button = _screen.find_child("Choice_a", true, false) as Button
	if wrong != null:
		wrong.pressed.emit()
	await _settle(4)
	await _shot("03_incorrect")

	# Speaker replay, then the correct answer and its star state.
	var replay: Button = _screen.find_child("ReplayWord", true, false) as Button
	if replay != null:
		replay.pressed.emit()
	await _settle(3)
	var right: Button = _screen.find_child("Choice_the", true, false) as Button
	if right != null:
		right.pressed.emit()
	await _settle(4)
	await _shot("04_correct")
	_report_rects("correct")

	# Finish the remaining nine items with their approved answers.
	_press("NEXT")
	await _settle(3)
	for index: int in range(1, 10):
		var items: Array = _screen.get_script().get_script_constant_map().get("ITEMS", []) as Array
		var row: Dictionary = items[index] as Dictionary
		var choice: Button = _screen.find_child(
			"Choice_%s" % str(row["answer"]), true, false) as Button
		if choice != null:
			choice.pressed.emit()
		await _settle(2)
		_press("NEXT")
		await _settle(2)
	await _shot("05_completion")

	if not _guard.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _press(caption: String) -> bool:
	for button: Button in _buttons(_screen):
		if button.text == caption:
			button.pressed.emit()
			return true
	return false


func _buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_buttons(child))
	return out


func _settle(frames: int) -> void:
	for _frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await _settle(2)
	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("CAPTURE FAILED: no image for %s" % tag)
		return
	var tier: String = "_mobile" if bool(_screen.get("mobile_layout_active")) else ""
	var path: String = "%s/explore_%s%s_%dx%d.png" % [
		_out_dir, tag, tier, image.get_width(), image.get_height()]
	if image.save_png(path) == OK:
		_shots += 1
		print("CAPTURE OK   %s" % path)
	else:
		print("CAPTURE FAIL %s" % path)


## Prints the measured rects of the controls that must stay reachable, in both
## logical and physical pixels. Under canvas_items+expand one logical px is
## window_height/720 physical px, so this is what proves the 88 px physical floor
## on a real window without needing to look at the PNG.
func _report_rects(tag: String) -> void:
	var window: Vector2i = get_window().size
	var physical_height: float = float(window.y) if window.y > 0 else 720.0
	print("LAYOUT %s window=%dx%d physical_per_logical=%.3f" % [
		tag, window.x, window.y, physical_height / 720.0])
	for node_name: String in [
		"HomeButton", "NextButton", "ReplayWord", "Choice_the", "Choice_a",
		"FeedbackPanel", "GamePanel", "QuestionScroll", "TitleSign", "TitleInset",
	]:
		var control: Control = _screen.find_child(node_name, true, false) as Control
		if control == null:
			print("RECT %-14s <absent>" % node_name)
			continue
		var rect: Rect2 = control.get_global_rect()
		var phys: Vector2 = rect.size * (physical_height / 720.0)
		print("RECT %-14s logical=%4.0fx%4.0f at (%4.0f,%4.0f)  physical=%4.0fx%4.0f" % [
			node_name, rect.size.x, rect.size.y, rect.position.x, rect.position.y,
			phys.x, phys.y])
