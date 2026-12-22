extends Node
## DIAGNOSTIC TOOL - captures the real Church Activity 4 PLAY states from a live window.
## Run:
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 --windowed `
##       scenes/tools/capture_church_kindness_play.tscn [-- --out=<dir>]

const SCREEN: String = "res://scenes/ui/ChurchKindnessPlay.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/church_activity4_play"
var _save: TestSaveGuard = null
var _screen: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_church_kindness_play")
	var char_id: String = "boy"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out_dir = ReviewPaths.build_screenshots() + "/" + argument.substr(6)
		elif argument.begins_with("--char="):
			char_id = argument.substr(7)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", char_id)
	if not GameState.unlocked_locations.has("church"):
		GameState.unlocked_locations.append("church")
	await get_tree().process_frame

	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(20)
	# The full-screen village builds in slices; wait for the real reveal.
	for _i: int in 600:
		if bool(_screen.get("church_ready")):
			break
		await get_tree().process_frame
	await _shot("01_introduction")

	_press("StartButton")
	await _settle(8)
	await _shot("02_q1_play")

	# Q1: answer is "They" (first item). Pick wrong first, then correct.
	_press_choice_by_text_wrong()
	await _settle(6)
	await _shot("03_q1_incorrect")
	_press_choice_by_target()
	await _settle(6)
	await _shot("04_q1_correct")

	# Go through a few more to get variety
	_next_if_visible()
	await _settle(8)
	await _shot("05_q2")
	_press_choice_by_target()
	await _settle(4)
	_next_if_visible()
	await _settle(8)
	await _shot("06_q3")
	_press_choice_by_target()
	await _settle(4)
	_next_if_visible()
	await _settle(8)
	await _shot("07_q4")

	# Jump to middle
	if _screen != null:
		_screen.set("item_index", 9) # Q10
		_screen.set("answered", false)
		_screen.call("_rebuild")
		await _settle(8)
		await _shot("08_q10")

	if _screen != null:
		_screen.set("item_index", 14) # Q15
		_screen.set("answered", false)
		_screen.call("_rebuild")
		await _settle(8)
		await _shot("09_q15")

	if _screen != null:
		_screen.set("item_index", 19) # Q20
		_screen.set("answered", false)
		_screen.call("_rebuild")
		await _settle(8)
		await _shot("10_q20")
		# Completion keeps the 3D Church behind the result card.
		_press_choice_by_target()
		await _settle(4)
		await _next_if_visible()
		await _settle(16)
		await _shot("11_completion")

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


func _press_choice_by_target() -> void:
	if _screen == null:
		return
	var target: String = str(_screen.call("_display_answer")).strip_edges().to_lower()
	for child: Node in _screen.find_children("*", "Button", true, false):
		if child is Button and String((child as Button).name).begins_with("Choice_"):
			if (child as Button).text.strip_edges().to_lower() == target:
				(child as Button).pressed.emit()
				return
	push_warning("capture: could not find choice for target '%s'" % target)


func _press_choice_by_text_wrong() -> void:
	if _screen == null:
		return
	var target: String = str(_screen.call("_display_answer")).strip_edges().to_lower()
	for child: Node in _screen.find_children("*", "Button", true, false):
		if child is Button and String((child as Button).name).begins_with("Choice_"):
			if (child as Button).text.strip_edges().to_lower() != target:
				(child as Button).pressed.emit()
				return


func _next_if_visible() -> void:
	if _screen == null:
		return
	var next: Button = _screen.find_child("NextButton", true, false) as Button
	if next != null and next.visible:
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
