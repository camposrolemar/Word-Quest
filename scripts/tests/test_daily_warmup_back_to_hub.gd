extends Node
## TEST-ONLY. Daily Word Warm-Up BACK returns to the Player Hub.
##
## WHAT THIS PROVES
##   * PlayerHub's DAILY TASK button opens HomeWordCorner in daily mode.
##   * Daily mode's BACK is wired to the dedicated handler, carries the Player Hub
##     tooltip, and returns to res://scenes/ui/PlayerHub.tscn through SceneRouter.
##   * PlayerHub's interface is rebuilt and initialized on return.
##   * The player's progress snapshot, isolated save contents and profile name are unchanged.
##   * Repeated BACK presses start only one scene transition.
##   * Regular Word Corner activity BACK still returns to the Word Corner hub in-place.
##
## WHAT THIS DOES NOT PROVE
##   Physical Android Back or real-device touch input. Transitions use the real signal and
##   router paths in headless Godot.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1800 \
##       res://scenes/ui/test_daily_warmup_back_to_hub_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/daily_warmup_back/local

const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const HOME_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const DAILY_BACK_TOOLTIP: String = "Back to the Player Hub"
const HUB_BACK_TOOLTIP: String = "Back to the Word Corner hub"

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null
var _count_transitions: bool = false
var _requested_paths: Array[String] = []
var _changed_paths: Array[String] = []


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_daily_warmup_back_to_hub")
	print("== Daily Word Warm-Up BACK -> Player Hub ==")
	await get_tree().process_frame

	if get_tree().current_scene == self:
		get_tree().current_scene = null
	SceneRouter.scene_change_requested.connect(_on_scene_change_requested)
	SceneRouter.scene_changed.connect(_on_scene_changed)

	GameState.reset_progress()
	GameState.set_profile("Daily Tester", "boy")
	HomeWordCorner.entry_view = "hub"
	await _frames(1)
	_check(_save.is_active(), "the test save guard is active")
	_check(SaveSystem.test_isolated(), "SaveSystem is in isolated test mode")
	_check(str(SaveSystem.save_path) == _save.path,
		"save I/O targets only the isolated test save (%s)" % str(SaveSystem.save_path))
	GameState.save_progress()
	await _frames(1)

	await _test_daily_back_to_hub()
	await _test_rapid_back_presses()
	await _test_regular_activity_back()
	_report()


# --- A. Daily Word Warm-Up round trip ----------------------------------------

func _test_daily_back_to_hub() -> void:
	print("")
	print("== A. PlayerHub -> DAILY TASK -> BACK -> PlayerHub ==")
	var progress_before: String = _progress_fingerprint()
	var save_before: String = _save_digest()

	_check(await _goto(PLAYER_HUB_SCENE), "isolated PlayerHub launch completed")
	var hub: Node = get_tree().current_scene
	_check(hub != null and hub.scene_file_path == PLAYER_HUB_SCENE,
		"the current scene is PlayerHub.tscn")
	_check(SceneRouter.current_scene_path() == PLAYER_HUB_SCENE,
		"the router reports PlayerHub as current (got '%s')" % SceneRouter.current_scene_path())
	if hub == null:
		return

	var daily_button: Button = hub.find_child("DailyTaskButton", true, false) as Button
	_check(daily_button != null and daily_button.is_visible_in_tree(),
		"the Player Hub exposes a visible DAILY TASK button")
	_check(daily_button != null and not daily_button.disabled,
		"DAILY TASK is enabled on a fresh profile")
	if daily_button == null:
		return

	daily_button.pressed.emit()
	var reached_daily: bool = await _await_scene(HOME_SCENE, 900)
	_check(reached_daily, "DAILY TASK opens HomeWordCorner")
	_check(SceneRouter.current_scene_path() == HOME_SCENE,
		"the daily warm-up scene is HomeWordCorner.tscn (got '%s')" % SceneRouter.current_scene_path())
	var screen: Node = get_tree().current_scene
	_check(screen is HomeWordCorner, "the current scene is a HomeWordCorner instance")
	if screen == null:
		return
	_check(str(screen.get("_view")) == "daily",
		"HomeWordCorner opened in daily mode (got '%s')" % str(screen.get("_view")))
	_check(HomeWordCorner.entry_view == "hub",
		"the one-shot entry_view request was consumed")
	var title: Label = screen.find_child("ActivityTitle", true, false) as Label
	_check(title != null and title.text == "MY DAILY WORD WARM-UP",
		"the daily heading is shown")

	var back: Button = screen.find_child("BackToHub", true, false) as Button
	_check(back != null and back.is_visible_in_tree(), "daily mode exposes a visible BACK button")
	if back == null:
		return
	_check(back.text == "BACK", "daily BACK carries the BACK caption")
	_check(back.tooltip_text == DAILY_BACK_TOOLTIP,
		"daily BACK tooltip points to the Player Hub (got '%s')" % back.tooltip_text)
	_check(_connected_method(back) == "_back_from_daily",
		"daily BACK is wired to _back_from_daily (got '%s')" % _connected_method(back))

	_begin_transition_count()
	back.pressed.emit()
	var back_to_hub: bool = await _await_scene(PLAYER_HUB_SCENE, 900)
	var requested_count: int = _requested_paths.size()
	var requested_first: String = _requested_paths[0] if requested_count > 0 else ""
	var changed_count: int = _changed_paths.size()
	var changed_first: String = _changed_paths[0] if changed_count > 0 else ""
	_end_transition_count()
	_check(back_to_hub, "daily BACK leaves HomeWordCorner and reaches PlayerHub")
	_check(requested_count == 1 and requested_first == PLAYER_HUB_SCENE,
		"BACK requested exactly one transition to PlayerHub (%d, '%s')" % [requested_count, requested_first])
	_check(changed_count == 1 and changed_first == PLAYER_HUB_SCENE,
		"the router performed exactly one scene change to PlayerHub (%d, '%s')" % [changed_count, changed_first])
	_check(SceneRouter.current_scene_path() == PLAYER_HUB_SCENE,
		"the returned scene is the exact PlayerHub.tscn resource (got '%s')" % SceneRouter.current_scene_path())

	var returned: Node = get_tree().current_scene
	_check(returned != null and returned.scene_file_path == PLAYER_HUB_SCENE,
		"get_tree().current_scene is a live PlayerHub instance")
	if returned != null:
		_check(returned is Control and (returned as Control).is_visible_in_tree(),
			"the returned Player Hub is visible")
		var menu: Control = returned.find_child("MenuPanel", true, false) as Control
		_check(menu != null and menu.is_visible_in_tree(),
			"the Player Hub menu panel is visible")
		var returned_daily: Button = returned.find_child("DailyTaskButton", true, false) as Button
		_check(returned_daily != null and returned_daily.is_visible_in_tree() and not returned_daily.disabled,
			"the returned DAILY TASK control is present and usable")
		var profile: Control = returned.find_child("ProfilePanel", true, false) as Control
		_check(profile != null and profile.is_visible_in_tree(),
			"the Player Hub profile panel is visible")
		var name_label: Label = returned.get("_name_label") as Label
		_check(name_label != null and name_label.text == "Daily Tester",
			"Player Hub _refresh_profile() initialized the learner name on return")
		_check(returned.find_child("BackToHub", true, false) == null
				and returned.find_child("ActivityShell", true, false) == null,
			"the daily activity UI is gone from the returned hub")
	else:
		_check(false, "the returned scene is a live Player Hub node")

	_check(_progress_fingerprint() == progress_before, "in-memory player progress is unchanged")
	_check(_save_digest() == save_before, "the isolated save contents are unchanged")


# --- B. Repeated BACK taps ---------------------------------------------------

func _test_rapid_back_presses() -> void:
	print("")
	print("== B. Rapid repeated BACK presses start one transition ==")
	var progress_before: String = _progress_fingerprint()
	var hub: Node = get_tree().current_scene
	_check(hub != null and hub.scene_file_path == PLAYER_HUB_SCENE,
		"a fresh Player Hub is current before the second round trip")
	if hub == null:
		return
	var daily_button: Button = hub.find_child("DailyTaskButton", true, false) as Button
	_check(daily_button != null, "DAILY TASK exists for the second round trip")
	if daily_button == null:
		return

	daily_button.pressed.emit()
	_check(await _await_scene(HOME_SCENE, 900), "DAILY TASK reopens the daily warm-up")
	var screen: Node = get_tree().current_scene
	var back: Button = screen.find_child("BackToHub", true, false) as Button if screen != null else null
	_check(back != null, "the daily warm-up exposes BACK for rapid presses")
	if back == null:
		return

	_begin_transition_count()
	back.pressed.emit()
	back.pressed.emit()
	back.pressed.emit()
	var arrived: bool = await _await_scene(PLAYER_HUB_SCENE, 900)
	var requested_count: int = _requested_paths.size()
	var requested_first: String = _requested_paths[0] if requested_count > 0 else ""
	var changed_count: int = _changed_paths.size()
	var changed_first: String = _changed_paths[0] if changed_count > 0 else ""
	_end_transition_count()
	_check(arrived, "rapid BACK presses still land on the Player Hub")
	_check(requested_count == 1 and requested_first == PLAYER_HUB_SCENE,
		"three rapid BACK presses started exactly one transition to PlayerHub (%d, '%s')"
			% [requested_count, requested_first])
	_check(changed_count == 1 and changed_first == PLAYER_HUB_SCENE,
		"the router performed exactly one scene change to PlayerHub (%d, '%s')"
			% [changed_count, changed_first])
	_check(not SceneRouter.is_changing_scene(), "the router is idle after the rapid-press transition")
	_check(SceneRouter.current_scene_path() == PLAYER_HUB_SCENE,
		"the rapid-press return stays on PlayerHub")
	_check(_progress_fingerprint() == progress_before, "rapid BACK leaves player progress unchanged")


# --- C. Regular Word Corner activities keep the hub back ---------------------

func _test_regular_activity_back() -> void:
	print("")
	print("== C. Regular Word Corner activity BACK still returns to the Word Corner hub ==")
	var progress_before: String = _progress_fingerprint()
	HomeWordCorner.entry_view = "step1"
	_check(await _goto(HOME_SCENE), "regular Word Corner activity opened directly")
	var screen: Node = get_tree().current_scene
	_check(screen != null and screen is HomeWordCorner, "a HomeWordCorner instance is current")
	if screen == null:
		return
	_check(str(screen.get("_view")) == "step1",
		"the step1 activity view is active (got '%s')" % str(screen.get("_view")))
	var back: Button = screen.find_child("BackToHub", true, false) as Button
	_check(back != null, "the regular activity exposes BACK")
	if back == null:
		return
	_check(back.tooltip_text == HUB_BACK_TOOLTIP,
		"regular activity BACK keeps the Word Corner tooltip (got '%s')" % back.tooltip_text)
	_check(_connected_method(back) == "_open_hub",
		"regular activity BACK stays wired to _open_hub (got '%s')" % _connected_method(back))

	_begin_transition_count()
	back.pressed.emit()
	await _frames(3)
	var requested_count: int = _requested_paths.size()
	_end_transition_count()
	_check(requested_count == 0,
		"regular activity BACK requests no scene transition (%d)" % requested_count)
	_check(get_tree().current_scene == screen and SceneRouter.current_scene_path() == HOME_SCENE,
		"regular activity BACK stays inside HomeWordCorner")
	_check(str(screen.get("_view")) == "hub",
		"regular activity BACK returns to the Word Corner hub view (got '%s')" % str(screen.get("_view")))
	_check(screen.find_child("ActivityGrid", true, false) != null,
		"the Word Corner activity grid is shown after regular BACK")
	_check(_progress_fingerprint() == progress_before,
		"regular activity BACK changes no saved progress")


# --- Helpers -----------------------------------------------------------------

func _goto(path: String) -> bool:
	if not SceneRouter.goto_scene(path):
		_check(false, "SceneRouter accepted '%s'" % path)
		return false
	var arrived: bool = await _await_scene(path, 900)
	_check(arrived, "scene change to '%s' completed" % path.get_file())
	return arrived


func _await_scene(path: String, max_frames: int) -> bool:
	for _frame: int in max_frames:
		await get_tree().process_frame
		if not SceneRouter.is_changing_scene() and SceneRouter.current_scene_path() == path:
			await _frames(4)
			return true
	return false


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _connected_method(button: Button) -> String:
	for connection: Dictionary in button.pressed.get_connections():
		var callback: Callable = connection.get("callable", Callable()) as Callable
		if callback.is_valid():
			return callback.get_method()
	return ""


func _progress_fingerprint() -> String:
	return JSON.stringify(GameState.to_dictionary())


func _save_digest() -> String:
	var path: String = str(SaveSystem.save_path)
	if path.is_empty() or not FileAccess.file_exists(path):
		return "absent"
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "unreadable"
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return "%d:%s" % [bytes.size(), context.finish().hex_encode()]


func _begin_transition_count() -> void:
	_requested_paths.clear()
	_changed_paths.clear()
	_count_transitions = true


func _end_transition_count() -> void:
	_count_transitions = false


func _on_scene_change_requested(path: String) -> void:
	if _count_transitions:
		_requested_paths.append(path)


func _on_scene_changed(path: String) -> void:
	if _count_transitions:
		_changed_paths.append(path)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("   %d check(s), %d failure(s)" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS - Daily Word Warm-Up BACK returns to the Player Hub.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)
