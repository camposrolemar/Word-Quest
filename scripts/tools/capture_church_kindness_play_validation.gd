extends Node
## Validation capture for Church Activity 4 PLAY post-layout-fix.
## Run windowed at specific resolutions, e.g.:
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 --windowed scenes/tools/capture_church_kindness_play_validation.tscn

const SCREEN: String = "res://scenes/ui/ChurchKindnessPlay.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/church_activity4_play_validation"
var _save: TestSaveGuard = null
var _screen: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_church_kindness_play_validation")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for argument: String in args:
		if argument.begins_with("--out="):
			_out_dir = ReviewPaths.build_screenshots() + "/" + argument.substr(6)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	if not GameState.unlocked_locations.has("church"):
		GameState.unlocked_locations.append("church")
	await get_tree().process_frame

	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(30)
	await _shot("01_intro")

	# Start -> Q1
	_press("StartButton")
	await _settle(15)
	await _shot("02_q1")

	# Q1 wrong then correct feedback
	_press_choice_by_text_wrong()
	await _settle(10)
	await _shot("03_q1_incorrect")
	_press_choice_by_target()
	await _settle(10)
	await _shot("04_q1_correct")

	# Move to Q2 then to completion quickly by finishing
	_next_if_visible()
	await _settle(10)

	# Finish remaining 18 items by answering correctly
	var safety: int = 0
	while not bool(_screen.get("completed")) and safety < 30:
		_press_choice_by_target()
		await _settle(6)
		_next_if_visible()
		await _settle(6)
		safety += 1

	await _settle(15)
	if bool(_screen.get("completed")):
		await _shot("05_completion")
	else:
		await _shot("05_completion_not_reached")

	print("CAPTURE DONE - %d screenshot(s) in %s" % [_shots, _out_dir])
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


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("CAPTURE FAILED: no image for %s" % tag)
		return
	var vp: Vector2i = get_viewport().get_visible_rect().size
	var path: String = "%s/%s_%dx%d.png" % [_out_dir, tag, vp.x, vp.y]
	var error: int = image.save_png(path)
	if error == OK:
		_shots += 1
		print("CAPTURE OK   %s" % path)
	else:
		print("CAPTURE FAIL %s  error %d" % [path, error])
