extends SceneTree
## Save-isolation tests: the player's production profile must be untouchable from automation.
##
## WHAT THIS PROVES
##   A. Production and test saves are different files, and an automated run writes the latter.
##   A2. While test mode is active, a read, write or delete aimed at the production path is
##       refused, and the production file's fingerprint is unchanged afterwards.
##   B. The test runner started with a directory *outside* the test root fails closed:
##       it exits non-zero, explains how to enable isolation, and writes nothing.
##   C. A child Godot process writes a synthetic profile into an isolated directory; a second
##       child process started with the same directory reads it back. Neither opens production.
##   E. The read-only probe reads a COPIED production fixture inside the test tree, never the
##       live production save, and leaves the original byte-identical.
##
## The readable proof that this suite itself is isolated is the `save_isolation` and
## `production_save_integrity` records the runner prints after every suite.
##
## Run (isolation is mandatory -- without it this test fails closed rather than trusting itself):
##   Godot --headless --path <project> --script res://scripts/tests/test_save_isolation.gd \
##       -- --test-save-dir=user://__test_saves__/isolation/local

const SaveSystemScript := preload("res://scripts/autoload/save_system.gd")
const RUNNER: String = "res://scripts/tests/run_tests.gd"
const ISOLATION_PROBE: String = "res://scripts/tests/isolation_probe.gd"
const READONLY_SCENE: String = "res://scenes/tests/production_readonly_probe.tscn"
const PRODUCTION_PATH: String = "user://word_quest_save.json"
## The only synthetic identity an automated run may use. A real learner's name must never be a
## test fixture.
const TEST_PLAYER_NAME: String = "TEST_PLAYER_ONLY"

var _failures: int = 0
var _gs: Node = null
var _save_system: Node = null
var _guard: TestSaveGuard = null


func _initialize() -> void:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_gs = loop.root.get_node_or_null("GameState") if loop != null else null
	_save_system = loop.root.get_node_or_null("SaveSystem") if loop != null else null
	if _gs == null or _save_system == null:
		_fail("the GameState / SaveSystem autoloads are unavailable")
		_finish()
		return
	_guard = TestSaveGuard.new("test_save_isolation")
	if _guard.path.is_empty():
		_fail("this run is not isolated, so the isolation tests cannot be trusted")
		_finish()
		return

	var production_before: Dictionary = _production_pair()
	_test_distinct_paths()
	_test_production_access_is_refused()
	_test_runner_refuses_without_isolation()
	_test_fresh_process_isolated_restart()
	_test_plain_launch_loads_production()
	_check(str(production_before) == str(_production_pair()),
		"the whole isolation test left the production save and .bak untouched")
	_finish()


# --- Test A ------------------------------------------------------------------

## The two saves are different files, and this run's writes land in the isolated one.
func _test_distinct_paths() -> void:
	print("== Test A: production and test saves are different files ==")
	_check(bool(_save_system.call("test_isolated")), "this suite runs in isolated test mode")
	_check(not bool(_save_system.call("uses_production_save")),
		"the open save is not the production save")
	var path: String = str(_save_system.get("save_path"))
	_check(path != PRODUCTION_PATH, "the test save path differs from the production path")
	_check(path.begins_with(SaveSystemScript.TEST_ROOT + "/"), "the test save lives under the test root")
	_check(_guard.path != PRODUCTION_PATH, "the guard's file is not the production save")
	_check(TEST_PLAYER_NAME != "Joyboy" and TEST_PLAYER_NAME != "Road Block Girl",
		"the fixture identity is synthetic ('%s')" % TEST_PLAYER_NAME)

	_gs.call("reset_progress")
	_gs.call("set_profile", TEST_PLAYER_NAME, "boy")
	_gs.call("record_attempt", "home", 10, 10)
	_check(bool(_gs.call("save_progress")), "the synthetic profile is written")
	var written: Dictionary = _save_system.call("read_save")
	_check(str(written.get("player_name", "")) == TEST_PLAYER_NAME,
		"the synthetic profile was written to the isolated path")
	_check(str(_gs.get("player_name")) == TEST_PLAYER_NAME,
		"the synthetic identity is what this run registered")
	print("")


# --- Test A2 -----------------------------------------------------------------

## Nothing aimed at the production file may work while test mode is active, and the real file
## must be byte-identical afterwards.
func _test_production_access_is_refused() -> void:
	print("== Test A2: the production save is refused while test mode is active ==")
	var before: Dictionary = _save_system.call("production_fingerprint")
	var isolated_path: String = str(_save_system.get("save_path"))
	_save_system.set("save_path", PRODUCTION_PATH)
	_check(bool(_save_system.call("uses_production_save")),
		"the service is now aimed at the production path")
	_check(not bool(_save_system.call("write_save", {"player_name": "ATTACKER"})),
		"write_save() to the production path is refused")
	_check((_save_system.call("read_save") as Dictionary).is_empty(),
		"read_save() from the production path is refused")
	_check(not bool(_save_system.call("delete_save")), "delete_save() of the production path is refused")
	_check(not bool(_save_system.call("has_save")), "has_save() does not report the production file")
	_save_system.set("save_path", isolated_path)
	var after: Dictionary = _save_system.call("production_fingerprint")
	_check(str(before) == str(after),
		"the production save is unchanged (%s)" % str(_save_system.call("describe_fingerprint", after)))
	print("")


# --- Test B ------------------------------------------------------------------

## A runner launched without isolation must refuse to run at all.
func _test_runner_refuses_without_isolation() -> void:
	print("== Test B: the runner fails closed without the isolation argument ==")
	var before: Dictionary = _save_system.call("production_fingerprint")
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--script", RUNNER,
		"--",
		# A directory outside the test root must be refused, never normalised into use.
		"--test-save-dir=user://not_the_test_root/x",
	])
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	_check(code != 0, "the runner exits non-zero (code %d)" % code)
	_check(combined.contains("NO TEST-SAVE ISOLATION"), "the runner says why it refused")
	_check(combined.contains("--test-save-suite"), "the error explains how to enable isolated test mode")
	_check(not combined.contains("HEADLESS TESTS"), "no test was started")
	var after: Dictionary = _save_system.call("production_fingerprint")
	_check(str(before) == str(after), "the refused run wrote nothing to the production save")
	print("")


# --- Test C ------------------------------------------------------------------

## One child process saves synthetic progress; a second child with the same directory loads it.
func _test_fresh_process_isolated_restart() -> void:
	print("== Test C: fresh-process restart inside the isolated directory ==")
	var dir: String = "%s/fresh_process" % str(_save_system.get("test_dir"))
	var before: Dictionary = _save_system.call("production_fingerprint")

	var written: Dictionary = _run_child(ISOLATION_PROBE, dir, PackedStringArray(["write"]))
	_echo_child(written)
	_check(int(written["code"]) == 0, "the first child process exited cleanly (code %d)" % int(written["code"]))
	_check(str(written["output"]).contains("PROBE RESULT: PASS"),
		"the first child wrote the synthetic profile into the isolated directory")
	_check(FileAccess.file_exists("%s/%s" % [dir, SaveSystemScript.TEST_FILE_NAME]),
		"the synthetic save exists in the isolated directory")

	var restored: Dictionary = _run_child(ISOLATION_PROBE, dir, PackedStringArray(["read"]))
	_echo_child(restored)
	_check(int(restored["code"]) == 0, "the second child process exited cleanly (code %d)" % int(restored["code"]))
	_check(str(restored["output"]).contains("PROBE RESULT: PASS"),
		"the second child loaded the same synthetic profile")
	_check(str(restored["output"]).contains("the synthetic learner name survives the relaunch"),
		"the synthetic profile survived a real process restart")

	var after: Dictionary = _save_system.call("production_fingerprint")
	_check(str(before) == str(after), "the restart pair never touched the production save")
	print("")


# --- Test E ------------------------------------------------------------------

## A plain launch (read-only flag only) still sees the real profile and writes nothing.
## The suite never opens the live file: it reads a byte copy inside the test tree.
func _test_plain_launch_loads_production() -> void:
	print("== Test E: the read-only probe reads a COPIED production fixture ==")
	var before: Dictionary = _production_pair()
	var fixture: Dictionary = _copy_production_fixture()
	_check(not fixture.is_empty(), "the production fixture was copied into the test tree")
	if fixture.is_empty():
		return
	var probed: Dictionary = _run_scene(READONLY_SCENE, PackedStringArray([
		"--test-save-dir=%s" % str(fixture["dir"]),
		"--expect-size=%d" % int(fixture["size"]),
		"--expect-sha=%s" % str(fixture["sha"]),
	]))
	_echo_child(probed)
	_check(int(probed["code"]) == 0,
		"the read-only probe exited cleanly (code %d)" % int(probed["code"]))
	_check(str(probed["output"]).contains("PROBE SOURCE=fixture"),
		"the probe used the copied fixture, not the live save")
	_check(str(probed["output"]).contains("PROBE RESULT: PASS"),
		"the copied fixture loaded as a real profile")
	_check(str(before) == str(_production_pair()),
		"production save and .bak byte-identical after the probe")
	print("")
	print("")


# --- helpers -----------------------------------------------------------------

func _run_child(script_path: String, test_dir: String, extra: PackedStringArray) -> Dictionary:
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "600",
		"--script", script_path,
		"--",
	])
	if not test_dir.is_empty():
		args.append("--test-save-dir=%s" % test_dir)
	for value: String in extra:
		args.append(value)
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	return {"code": code, "output": combined}


func _run_scene(scene_path: String, extra: PackedStringArray) -> Dictionary:
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "600",
		scene_path,
		"--",
	])
	for value: String in extra:
		args.append(value)
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	return {"code": code, "output": combined}


## Echoes the child's own assertions, so the suite log shows what the other process checked.
func _echo_child(result: Dictionary) -> void:
	for line: String in str(result["output"]).split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("ok ") or trimmed.begins_with("FAIL ") or trimmed.begins_with("PROBE "):
			print("   [child] %s" % trimmed)


func _production_pair() -> Dictionary:
	return {
		"save": SaveSystemScript.fingerprint_file(PRODUCTION_PATH),
		"bak": SaveSystemScript.fingerprint_file(PRODUCTION_PATH + ".bak"),
	}


## Copies the production profile into an isolated fixture directory. The live
## file is only ever opened READ; nothing is written beside it.
func _copy_production_fixture() -> Dictionary:
	var fixture_dir: String = "%s/production_fixture" % str(_save_system.get("test_dir"))
	var fixture_path: String = "%s/%s" % [fixture_dir, SaveSystemScript.TEST_FILE_NAME]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(fixture_dir))
	var source: FileAccess = FileAccess.open(PRODUCTION_PATH, FileAccess.READ)
	if source == null:
		return {}
	var bytes: PackedByteArray = source.get_buffer(source.get_length())
	source.close()
	var out: FileAccess = FileAccess.open(fixture_path, FileAccess.WRITE)
	if out == null:
		return {}
	out.store_buffer(bytes)
	out.close()
	var snapshot: Dictionary = SaveSystemScript.fingerprint_file(fixture_path)
	return {"dir": fixture_dir, "path": fixture_path,
		"size": int(snapshot.get("size", 0)), "sha": str(snapshot.get("sha256", ""))}


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	if _guard != null and not _guard.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("RESULT: PASS - 0 error(s).")
		quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	quit(1)
