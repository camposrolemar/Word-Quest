extends Node
## DIAGNOSTIC TOOL - captures the Day 2-4 Word Trail screens from the real window.
##
## Not part of the game. Every PNG is read back from the live framebuffer at the requested
## window size. The screen is the shipped scene and is opened through the same static entry
## contract the Player Hub uses.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_word_trail.tscn
##
## Output: <project>-review/build/screenshots/word_trail/

const SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const HUB: String = "res://scenes/ui/PlayerHub.tscn"
const LOCATIONS: Array[String] = ["road", "church", "sari_sari_store"]

var _out_dir: String = ReviewPaths.build_screenshots() + "/word_trail"
var _save: TestSaveGuard = null
var _screen: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_word_trail")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true

	# A hard failsafe: this tool runs a real window, and a missing quit would leave the
	# capture waiting forever with no result.
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		push_error("capture: timed out before finishing")
		get_tree().quit(2))

	_reset_profile()
	await get_tree().process_frame

	# Locked state before anything is completed. The capture tool is explicit about the
	# review switch so this shot stays meaningful even though the project has review mode on.
	ActivityReviewMode.set_test_override(false)
	await _open("church", "hub")
	await _shot("locked_church")

	# The same fresh profile with review mode on: Church opens without completing anything.
	ActivityReviewMode.set_test_override(true)
	await _open("church", "hub")
	await _shot("review_mode_church")
	ActivityReviewMode.set_test_override(false)

	# Unlock everything through the real completion path so every activity is reachable.
	GameState.record_attempt("home", 20, 20)
	GameState.record_attempt("road", 20, 20)
	GameState.record_attempt("church", 20, 20)
	GameState.record_attempt("sari_sari_store", 20, 20)
	GameState.record_daily("home", 10, 10, [])
	GameState.record_daily("road", 10, 10, [])
	GameState.record_daily("church", 10, 10, [])
	GameState.record_daily("sari_sari_store", 10, 10, [])
	await get_tree().process_frame

	for location: String in LOCATIONS:
		await _open(location, "daily")
		await _shot("%s_01_daily" % location)
		for index: int in 4:
			await _open(location, "step%d" % (index + 1))
			await _shot("%s_0%d_%s" % [location, index + 2, ["learn", "explore", "simulate", "play"][index]])

	await _capture_hub_cards()
	print("CAPTURE DONE - %d screenshot(s) in %s" % [_shots, _out_dir])
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _open(location: String, view: String) -> void:
	_clear_screen()
	WordTrailSession.entry_location = location
	WordTrailSession.entry_view = view
	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(8)


func _capture_hub_cards() -> void:
	_reset_profile()
	await _capture_hub("hub_01_home")
	GameState.record_attempt("home", 20, 20)
	GameState.record_daily("home", 10, 10, [])
	await _capture_hub("hub_02_road")
	GameState.record_attempt("road", 20, 20)
	GameState.record_daily("road", 10, 10, [])
	await _capture_hub("hub_03_church")
	GameState.record_attempt("church", 20, 20)
	GameState.record_daily("church", 10, 10, [])
	await _capture_hub("hub_04_store")


func _capture_hub(tag: String) -> void:
	_clear_screen()
	_screen = (load(HUB) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(10)
	await _shot(tag)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture: no framebuffer image for %s" % tag)
		return
	var size: Vector2i = image.get_size()
	var path: String = "%s/%s_%dx%d.png" % [_out_dir, tag, size.x, size.y]
	var status: int = image.save_png(path)
	if status != OK:
		push_error("capture: could not save %s (error %d)" % [path, status])
		return
	_shots += 1
	print("  shot %s" % path)


## PlayerHub redirects to character select when the profile is empty, so every hub state
## needs the temporary profile that a new player would have.
func _reset_profile() -> void:
	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")


func _clear_screen() -> void:
	if _screen != null and is_instance_valid(_screen):
		get_tree().root.remove_child(_screen)
		_screen.queue_free()
	_screen = null


func _settle(frames: int) -> void:
	for _frame: int in frames:
		await get_tree().process_frame
