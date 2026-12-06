extends SceneTree
## Fresh-process half of the save-isolation proof.
##
## Started by `test_save_isolation.gd` as a separate Godot process, so this is a genuine
## relaunch: one process writes a synthetic profile into an isolated directory, a second
## process started with the same directory must read it back, and neither may touch the
## player's production save.
##
## Modes (the `--` separates Godot's own arguments from these):
##   Godot --headless --path <project> --script res://scripts/tests/isolation_probe.gd \
##       -- --test-save-dir=user://__test_saves__/isolation/<run> write
##   ... read
##   ... refuse            (deliberately no directory: the save layer must refuse everything)
##
## Prints `PROBE RESULT: PASS` or `PROBE RESULT: FAIL - <n> error(s)` and exits accordingly.

const TEST_PLAYER_NAME: String = "TEST_PLAYER_ONLY"
const WORLD_ID: String = "village_world"
const SAMPLE_POSITION: Vector3 = Vector3(3.25, 0.05, -18.5)
const SAMPLE_ROTATION: float = 0.5
const PRODUCTION_PATH: String = "user://word_quest_save.json"

var _failures: int = 0
var _gs: Node = null
var _save_system: Node = null
var _mode: String = ""


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_save_system = root.get_node_or_null("SaveSystem")
	for arg: String in OS.get_cmdline_user_args():
		if arg in ["write", "read", "refuse"]:
			_mode = arg
	if _gs == null or _save_system == null:
		_fail("the autoloads are unavailable in the probe process")
		_finish()
		return
	match _mode:
		"write":
			_run_write()
		"read":
			_run_read()
		"refuse":
			_run_refuse()
		_:
			_fail("the probe needs one of the modes: write, read, refuse")
	_finish()


## Writes a deterministic synthetic profile. No real learner data is used or needed.
func _run_write() -> void:
	_check(bool(_save_system.call("test_isolated")), "the writing process is in isolated test mode")
	_check(not bool(_save_system.call("uses_production_save")),
		"the writing process is not using the production save")
	if not bool(_save_system.call("test_isolated")):
		return
	_gs.call("reset_progress")
	_gs.call("set_profile", TEST_PLAYER_NAME, "boy")
	_gs.call("record_attempt", "home", 10, 10)
	_check(bool(_gs.call("save_player_position", SAMPLE_POSITION, SAMPLE_ROTATION, WORLD_ID)),
		"the synthetic resume point is written")
	_check(bool(_gs.call("save_progress")), "the synthetic profile is written")
	var path: String = str(_save_system.get("save_path"))
	_check(FileAccess.file_exists(path), "the synthetic profile went to the isolated path")
	_check(path != PRODUCTION_PATH, "the synthetic profile did not go to the production path")


## Reads the profile the previous process left behind, through the same isolated directory.
func _run_read() -> void:
	_check(bool(_save_system.call("test_isolated")), "the reading process is in isolated test mode")
	_check(str(_save_system.get("save_path")) != PRODUCTION_PATH,
		"the reading process did not open the production save")
	if not bool(_save_system.call("test_isolated")):
		return
	# A `--script` main loop does not run the autoload `_ready()`, so load explicitly the way a
	# cold start does -- through the isolated path only.
	_check(bool(_gs.call("load_progress")), "the synthetic profile loads from the isolated save file")
	_check(str(_gs.get("player_name")) == TEST_PLAYER_NAME,
		"the synthetic learner name survives the relaunch (got '%s')" % str(_gs.get("player_name")))
	_check(str(_gs.get("character_id")) == "boy", "the synthetic character survives the relaunch")
	_check(int(_gs.call("best_correct", "home")) == 10, "the synthetic score survives the relaunch")
	var position: Dictionary = _gs.call("saved_player_position", WORLD_ID)
	_check(position.size() == 2, "the synthetic resume point survives the relaunch")
	if position.size() == 2:
		var saved: Vector3 = position.get("position", Vector3.ZERO)
		_check(saved.is_equal_approx(SAMPLE_POSITION), "the synthetic resume point is exactly where it was written")
		_check(is_equal_approx(float(position.get("rotation_y", 0.0)), SAMPLE_ROTATION),
			"the synthetic facing direction survives the relaunch")


## A test process with no isolated directory must be unable to read or write anything.
func _run_refuse() -> void:
	_check(not bool(_save_system.call("test_isolated")), "this process has no isolated directory")
	_check(str(_save_system.get("save_path")) == PRODUCTION_PATH,
		"without isolation the service still resolves the production path")
	var guard: TestSaveGuard = TestSaveGuard.new("isolation_probe_refused")
	_check(guard.path.is_empty(), "an un-isolated guard creates no save file")
	_check(not bool(_save_system.get("test_mode")), "an un-isolated run is not in test mode")
	_check(bool(_save_system.get("writes_locked")), "an un-isolated run locks the save layer")
	var wrote: bool = bool(_save_system.call("write_save", {"player_name": TEST_PLAYER_NAME}))
	_check(not wrote, "a direct write to the production save is refused")
	_check(not bool(_gs.call("save_progress")), "GameState.save_progress() is refused")
	_check((_save_system.call("read_save") as Dictionary).is_empty(),
		"the production save cannot be read either")
	_check(not bool(_save_system.call("delete_save")), "the production save cannot be deleted")


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("PROBE RESULT: PASS")
		quit(0)
		return
	print("PROBE RESULT: FAIL - %d error(s)" % _failures)
	quit(1)
