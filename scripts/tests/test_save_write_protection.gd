extends SceneTree
## Save write-protection tests: automated headless boots must never write the
## real learner profile, while normal interactive launches keep full access.
##
## WHAT THIS PROVES
##   A. A child pointed at a directory OUTSIDE the test root is locked out:
##      its attempted async write is refused and production is byte-identical.
##   B. Isolated child (`--test-save-dir`): test mode resolves, the write lands
##      in the isolated directory, production untouched.
##   C. Worker recheck: a write dispatched to the worker after locking is
##      refused at worker time and creates no file.
##   D. Launch-shape resolution is proved SYNTHETICALLY (no process is
##      launched): interactive = production/unlocked, automation without
##      isolation = locked, read-only = locked, directory or WQ_TEST_SAVE_DIR =
##      isolated in any launch shape.
##   E. Read-only probe against a COPIED production fixture inside the test
##      tree: the live production save is never opened, and the copy has the
##      exact size and hash of the original.
##
## Run (isolation is mandatory):
##   Godot --headless --path <project> --script res://scripts/tests/test_save_write_protection.gd \
##       -- --test-save-dir=user://__test_saves__/write_protection/local

const SaveSystemScript := preload("res://scripts/autoload/save_system.gd")
## NOTE: the scene probe deliberately lives under scenes/tools/, NOT scenes/tests/:
## any .tscn under a tests/ path is automation by definition, which would make a
## flag-free "normal mode" launch impossible to stage.
const SCENE_PROBE: String = "res://scenes/tools/save_mode_probe.tscn"
const SCRIPT_PROBE: String = "res://scripts/tests/save_mode_probe.gd"
const READONLY_SCENE: String = "res://scenes/tests/production_readonly_probe.tscn"
const PRODUCTION_PATH: String = "user://word_quest_save.json"

var _failures: int = 0
var _save_system: Node = null
var _guard: TestSaveGuard = null


func _initialize() -> void:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_save_system = loop.root.get_node_or_null("SaveSystem") if loop != null else null
	if _save_system == null:
		_fail("the SaveSystem autoload is unavailable")
		_finish()
		return
	_guard = TestSaveGuard.new("test_save_write_protection")
	if _guard.path.is_empty():
		_fail("this run is not isolated, so the write-protection tests cannot be trusted")
		_finish()
		return

	_check(bool(_save_system.call("test_isolated")), "this suite itself runs isolated")
	var before: Dictionary = _production_fingerprint()

	_test_headless_smoke_locked(before)
	_test_isolated_write_allowed(before)
	_test_worker_recheck(before)
	_test_synthetic_resolution(before)
	_test_readonly_probe(before)

	var after: Dictionary = _production_fingerprint()
	_check(str(before) == str(after),
		"production save byte-identical across every child (%s)"
		% str(_save_system.call("describe_fingerprint", after)))
	_finish()


# --- A: headless smoke without isolation must fail closed ---------------------

func _test_headless_smoke_locked(before: Dictionary) -> void:
	print("== A: a child outside the test root cannot write production ==")
	# Scene launch with --headless/--quit-after and an explicit directory OUTSIDE
	# the test root: SaveSystem refuses the path and locks every write.
	var smoked: Dictionary = _run_scene(
		SCENE_PROBE, "user://not_the_test_root/x", PackedStringArray(["--probe-write"]))
	_echo(smoked)
	_check(int(smoked["code"]) == 0, "smoke child exited cleanly (code %d)" % int(smoked["code"]))
	_check(str(smoked["output"]).contains("writes_locked=true"),
		"an out-of-root directory resolves locked out")
	_check(str(smoked["output"]).contains("WRITE accepted=false"),
		"the smoke child's write attempt was refused")
	_check(str(before) == str(_production_fingerprint()),
		"production save and .bak unchanged by the locked child")
	print("")


# --- B: isolated child writes only inside the test tree ------------------------

func _test_isolated_write_allowed(before: Dictionary) -> void:
	print("== B: isolated child writes inside the test tree ==")
	var dir: String = "%s/smoke_write" % str(_save_system.get("test_dir"))
	var child: Dictionary = _run_scene(SCENE_PROBE, dir, PackedStringArray(["--probe-write"]))
	_echo(child)
	_check(int(child["code"]) == 0, "isolated child exited cleanly (code %d)" % int(child["code"]))
	_check(str(child["output"]).contains("MODE test_mode=true writes_locked=false"),
		"isolated child resolves test mode with writes unlocked")
	_check(str(child["output"]).contains("WRITE accepted=true"),
		"isolated child's write was accepted")
	_check(FileAccess.file_exists("%s/%s" % [dir, SaveSystemScript.TEST_FILE_NAME]),
		"the write landed in the isolated directory")
	_check(_mode_path(str(child["output"])) == "%s/%s" % [dir, SaveSystemScript.TEST_FILE_NAME],
		"the isolated child resolved its own save file")
	var inherited_env: String = OS.get_environment("WQ_TEST_SAVE_DIR")
	if not inherited_env.is_empty():
		_check(str(child["output"]).contains("env=%s" % inherited_env),
			"the isolated child inherited WQ_TEST_SAVE_DIR")
	_check(str(before) == str(_production_fingerprint()),
		"production save unchanged by the isolated write")
	print("")


# --- C: worker-time recheck -----------------------------------------------------

func _test_worker_recheck(before: Dictionary) -> void:
	print("== C: async worker rechecks permission at write time ==")
	var dir: String = "%s/worker" % str(_save_system.get("test_dir"))
	var child: Dictionary = _run_child(SCRIPT_PROBE, dir, PackedStringArray(["worker"]))
	_echo(child)
	_check(int(child["code"]) == 0, "worker child exited cleanly (code %d)" % int(child["code"]))
	_check(str(child["output"]).contains("write refused at worker time"),
		"the locked worker refused its captured write")
	_check(not FileAccess.file_exists("%s/%s" % [dir, SaveSystemScript.TEST_FILE_NAME]),
		"no file was created by the refused worker write")
	_check(_mode_path(str(child["output"])) == "%s/%s" % [dir, SaveSystemScript.TEST_FILE_NAME],
		"the worker child resolved its own save file")
	_check(str(before) == str(_production_fingerprint()),
		"production save unchanged by the worker probe")
	print("")


# --- D: launch shapes, proved synthetically -------------------------------------

func _test_synthetic_resolution(before: Dictionary) -> void:
	print("== D: launch shapes are proved synthetically (nothing is launched) ==")
	var normal: Dictionary = SaveSystemScript.resolve_launch(PackedStringArray(), false, "")
	_check(not bool(normal["test_mode"]) and not bool(normal["locked"]),
		"an interactive launch resolves production, unlocked")
	var automated: Dictionary = SaveSystemScript.resolve_launch(PackedStringArray(), true, "")
	_check(not bool(automated["test_mode"]) and bool(automated["locked"]),
		"automation without isolation is locked out")
	var read_only: Dictionary = SaveSystemScript.resolve_launch(
		PackedStringArray(["--allow-production-read"]), false, "")
	_check(bool(read_only["read_only"]) and bool(read_only["locked"]),
		"the read-only shape locks writes")
	var isolated: Dictionary = SaveSystemScript.resolve_launch(
		PackedStringArray(["--test-save-dir=user://__test_saves__/x"]), false, "")
	_check(bool(isolated["test_mode"]), "a test directory isolates any launch shape")
	var from_env: Dictionary = SaveSystemScript.resolve_launch(
		PackedStringArray(), false, "user://__test_saves__/env")
	_check(bool(from_env["test_mode"]),
		"WQ_TEST_SAVE_DIR isolates a windowed launch with no flags")
	_check(str(before) == str(_production_fingerprint()),
		"production save and .bak unchanged (no process was launched)")
	print("")


# --- E: read-only probe against a copied fixture --------------------------------

func _test_readonly_probe(before: Dictionary) -> void:
	print("== E: read-only probe reads a COPIED production fixture ==")
	var fixture: Dictionary = _copy_production_fixture()
	_check(not fixture.is_empty(), "the production fixture was copied into the test tree")
	if fixture.is_empty():
		print("")
		return
	var probed: Dictionary = _run_scene(READONLY_SCENE, str(fixture["dir"]),
		PackedStringArray([
			"--expect-size=%d" % int(fixture["size"]),
			"--expect-sha=%s" % str(fixture["sha"]),
		]))
	_echo(probed)
	_check(int(probed["code"]) == 0, "read-only child exited cleanly (code %d)" % int(probed["code"]))
	_check(str(probed["output"]).contains("PROBE SOURCE=fixture"),
		"the probe used the copied fixture, not the live save")
	_check(str(probed["output"]).contains("PROBE RESULT: PASS"),
		"the copied fixture loaded as a real profile")
	_check(str(before) == str(_production_fingerprint()),
		"production save and .bak byte-identical after the read-only probe")
	print("")


# --- helpers ---------------------------------------------------------------------

## The profile AND its .bak: a write rotates the old bytes into .bak, so a pair
## check catches a write even if the main file were rewritten back.
func _production_fingerprint() -> Dictionary:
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


## The `path=` field of a probe's MODE line, or "" when the probe did not print one.
func _mode_path(output: String) -> String:
	for line: String in output.split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("MODE ") and trimmed.contains("path="):
			return trimmed.get_slice("path=", 1).strip_edges()
	return ""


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
	return _execute(args)


func _run_scene(scene_path: String, test_dir: String, extra: PackedStringArray) -> Dictionary:
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "600",
		scene_path,
		"--",
	])
	if not test_dir.is_empty():
		args.append("--test-save-dir=%s" % test_dir)
	for value: String in extra:
		args.append(value)
	return _execute(args)


func _execute(args: PackedStringArray) -> Dictionary:
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	return {"code": code, "output": combined}


func _echo(result: Dictionary) -> void:
	for line: String in str(result["output"]).split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("MODE ") or trimmed.begins_with("WRITE ") \
				or trimmed.begins_with("WORKER ") or trimmed.begins_with("PROBE ") \
				or trimmed.begins_with("ok ") or trimmed.begins_with("FAIL "):
			print("   [child] %s" % trimmed)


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
