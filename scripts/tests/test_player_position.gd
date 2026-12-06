extends SceneTree
## Persistent player position tests for WORD QUEST.
##
## The learner must resume where they stopped, not at the default spawn. These tests pin the
## save half of that contract: the transform round-trips through the real save file, a corrupt,
## out-of-range or other-world position is refused, and every existing profile field survives a
## position write untouched. The world half -- that `VillageWorld` actually puts the live avatar
## back and falls back to the spawn -- and the genuine restart are proven by
## `scripts/tests/position_restart_probe.gd`, which this test starts as a *separate Godot
## process* reading the persisted file.
##
## A TestSaveGuard keeps every write out of the player's real profile.
##
## Run: Godot --headless --script res://scripts/tests/test_player_position.gd

const WORLD_SCRIPT: String = "res://scripts/gameplay/village_world.gd"
const PROBE_SCRIPT: String = "res://scripts/tests/position_restart_probe.gd"
const WORLD_ID_FALLBACK: String = "village_world"
const SAMPLE_POSITION: Vector3 = Vector3(6.5, 0.05, -42.25)
const SAMPLE_ROTATION: float = 1.75
const POSITION_TOLERANCE: float = 0.001

var _failures: int = 0
var _save: TestSaveGuard = null
var _gs = null
var _save_system: Node = null
var _world_id: String = WORLD_ID_FALLBACK


func _initialize() -> void:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_gs = loop.root.get_node_or_null("GameState") if loop != null else null
	_save_system = loop.root.get_node_or_null("SaveSystem") if loop != null else null
	if _gs == null or _save_system == null:
		_fail("the GameState / SaveSystem autoloads are unavailable")
		_finish()
		return
	_save = TestSaveGuard.new("test_player_position")
	if _save.path.is_empty():
		_fail("the save guard could not isolate this run")
		_finish()
		return
	_world_id = _read_world_id()
	_check(_world_id == WORLD_ID_FALLBACK, "VillageWorld declares the stable world id '%s'" % _world_id)

	_test_save_and_load()
	_test_spawn_fallback()
	_test_existing_progress_regression()
	_test_fresh_process_restart()
	_finish()


# --- Test A ------------------------------------------------------------------

## A known transform survives a save file round trip, position and facing included.
func _test_save_and_load() -> void:
	print("== Test A: save and load ==")
	_gs.reset_progress()
	_gs.set_profile("Ana", "girl")
	_check(_gs.save_player_position(SAMPLE_POSITION, SAMPLE_ROTATION, _world_id),
		"a valid transform is accepted and written")
	var in_memory: Dictionary = _gs.saved_player_position(_world_id)
	_check(not in_memory.is_empty(), "the transform is readable straight after the write")
	_check(_same_position(in_memory.get("position", Vector3.ZERO), SAMPLE_POSITION),
		"the in-memory position preserves x, y and z")
	_check(is_equal_approx(float(in_memory.get("rotation_y", 0.0)), SAMPLE_ROTATION),
		"the in-memory facing angle is preserved")

	var payload: Dictionary = _save_system.read_save()
	_check(payload.has("player_transform"), "the save file carries a 'player_transform' object")
	var stored: Dictionary = payload.get("player_transform", {})
	_check(bool(stored.get("has_saved_position", false)), "the file records 'has_saved_position'")
	_check(str(stored.get("world_id", "")) == _world_id, "the file records the world id")
	_check(str(stored.get("position", [])) == str([SAMPLE_POSITION.x, SAMPLE_POSITION.y, SAMPLE_POSITION.z]),
		"the position is stored as three plain numbers, not a stringified vector")

	_check(bool(_gs.load_progress()), "the save reloads")
	var reloaded: Dictionary = _gs.saved_player_position(_world_id)
	_check(not reloaded.is_empty(), "the transform survives the file round trip")
	_check(_same_position(reloaded.get("position", Vector3.ZERO), SAMPLE_POSITION),
		"x, y and z are preserved exactly through the file")
	_check(is_equal_approx(float(reloaded.get("rotation_y", 0.0)), SAMPLE_ROTATION),
		"the facing angle is preserved exactly through the file")
	print("")


# --- Test B ------------------------------------------------------------------

## No resume point, a rejected transform, corrupt data and another world's position all fall
## back to the default spawn rather than restoring something unusable.
func _test_spawn_fallback() -> void:
	print("== Test B: default spawn fallback ==")
	_gs.reset_progress()
	_gs.set_profile("Ana", "girl")
	_check(_gs.saved_player_position(_world_id).is_empty(),
		"a fresh profile has no resume point, so the default spawn is used")

	_check(not _gs.save_player_position(Vector3(NAN, 0.0, 0.0), 0.0, _world_id),
		"a NaN coordinate is rejected")
	_check(not _gs.save_player_position(Vector3(0.0, INF, 0.0), 0.0, _world_id),
		"an infinite coordinate is rejected")
	_check(not _gs.save_player_position(SAMPLE_POSITION, 0.0, ""),
		"an empty world id is rejected")
	_check(not _gs.save_player_position(Vector3(1.0e9, 0.0, 0.0), 0.0, _world_id),
		"an absurd magnitude is rejected")
	_check(_gs.saved_player_position(_world_id).is_empty(),
		"a rejected write never replaces the stored resume point")

	_gs.save_player_position(SAMPLE_POSITION, SAMPLE_ROTATION, "some_other_world")
	_check(_gs.saved_player_position(_world_id).is_empty(),
		"a position saved in another world is not applied to this one")

	# Corrupt JSON on disk: the reader must fall back, not raise.
	_write_raw('{"version":2,"payload":{"player_name":"Ana","character_id":"girl",'
		+ '"player_transform":{"has_saved_position":true,"world_id":"%s",'
		% _world_id
		+ '"position":["left",0,0],"rotation_y":0}}}')
	_gs.load_progress()
	_check(_gs.saved_player_position(_world_id).is_empty(),
		"a corrupt stored position is ignored instead of restored")

	_write_raw('{"version":2,"payload":{"player_name":"Ana","character_id":"girl",'
		+ '"player_transform":{"has_saved_position":true,"world_id":"%s",'
		% _world_id
		+ '"position":[0,0],"rotation_y":0}}}')
	_gs.load_progress()
	_check(_gs.saved_player_position(_world_id).is_empty(),
		"a truncated position array is ignored instead of restored")

	_gs.reset_progress()
	_gs.set_profile("Ana", "girl")
	_gs.save_progress()
	_check(_gs.saved_player_position(_world_id).is_empty(),
		"a save written without a position loads as 'use the spawn'")
	print("")


# --- Test F ------------------------------------------------------------------

## Adding the resume point must not disturb a single existing profile or progression field.
func _test_existing_progress_regression() -> void:
	print("== Test F: existing profile and progression regression ==")
	_gs.reset_progress()
	_gs.set_profile("Maria", "girl")
	_gs.record_attempt("home", 8, 10)
	var stars_before: int = int(_gs.stars)
	var level_before: int = int(_gs.level)
	var experience_before: int = int(_gs.experience)
	var unlocked_before: Array = Array(_gs.unlocked_locations)
	_gs.save_progress()

	_check(_gs.save_player_position(SAMPLE_POSITION, SAMPLE_ROTATION, _world_id),
		"a resume point is written on top of a real profile")
	_check(bool(_gs.load_progress()), "the save reloads")
	_check(str(_gs.player_name) == "Maria", "the player name is unchanged")
	_check(str(_gs.character_id) == "girl", "the selected character is unchanged")
	_check(int(_gs.stars) == stars_before, "stars are unchanged")
	_check(int(_gs.level) == level_before, "the level is unchanged")
	_check(int(_gs.experience) == experience_before, "experience is unchanged")
	_check(Array(_gs.unlocked_locations) == unlocked_before, "the unlocked locations are unchanged")
	_check(bool(_gs.is_mission_completed("home")), "activity completion is unchanged")
	_check(int(_gs.best_correct("home")) == 8, "the stored best score is unchanged")
	_check(_same_position(
		_gs.saved_player_position(_world_id).get("position", Vector3.ZERO), SAMPLE_POSITION),
		"the resume point is still there after the reload")
	print("")


# --- Test E ------------------------------------------------------------------

## The real thing: write a resume point, then start a brand new Godot process that reads the
## persisted file, builds the production `VillageWorld` and checks where the avatar stands.
func _test_fresh_process_restart() -> void:
	print("== Test E: full restart in a fresh process ==")
	_gs.reset_progress()
	_gs.set_profile("Resume", "girl")
	_check(_gs.save_player_position(SAMPLE_POSITION, SAMPLE_ROTATION, _world_id),
		"the resume point is persisted before the restart")
	if not FileAccess.file_exists(_save.path):
		_fail("the save file does not exist on disk before the restart")
		print("")
		return

	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "2400",
		"--script", PROBE_SCRIPT,
		"--",
		"--test-save-dir=%s" % _save.dir,
		str(SAMPLE_POSITION.x),
		str(SAMPLE_POSITION.y),
		str(SAMPLE_POSITION.z),
		str(SAMPLE_ROTATION),
	])
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	var passed: bool = code == 0 and combined.contains("PROBE RESULT: PASS")
	# The child's own assertions are the evidence for this test: echo the ones it made so the
	# suite log shows what the relaunched process actually checked.
	for line: String in combined.split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("ok ") or trimmed.begins_with("FAIL ") \
				or trimmed.begins_with("PROBE RESULT"):
			print("   [restarted process] %s" % trimmed)
	_check(code == 0, "the restarted process exited cleanly (code %d)" % code)
	_check(combined.contains("PROBE RESULT: PASS"),
		"the restarted process resumed at the saved position")
	if not passed:
		print("    --- restarted process output ---")
		print(combined)
		print("    --- end restarted process output ---")
	print("")


# --- helpers -----------------------------------------------------------------

func _read_world_id() -> String:
	var script: Script = load(WORLD_SCRIPT) as Script
	if script == null:
		return ""
	var constants: Dictionary = script.get_script_constant_map()
	return str(constants.get("WORLD_ID", ""))


func _same_position(a: Variant, b: Vector3) -> bool:
	if typeof(a) != TYPE_VECTOR3:
		return false
	var value: Vector3 = a
	return (
		absf(value.x - b.x) <= POSITION_TOLERANCE
		and absf(value.y - b.y) <= POSITION_TOLERANCE
		and absf(value.z - b.z) <= POSITION_TOLERANCE
	)


func _write_raw(contents: String) -> void:
	var file: FileAccess = FileAccess.open(_save.path, FileAccess.WRITE)
	if file == null:
		_fail("could not write the test save file")
		return
	file.store_string(contents)
	file.close()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("RESULT: PASS - 0 error(s).")
		quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	quit(1)
