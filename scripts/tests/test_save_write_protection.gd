extends SceneTree
## Save write-protection tests: automated headless boots must never write the
## real learner profile, while normal interactive launches keep full access.
##
## WHAT THIS PROVES
##   A. Headless smoke child (`--headless --quit-after`, no isolation): the save
##      layer locks itself, an attempted async write is refused, and the
##      production file is byte-identical afterwards.
##   B. Isolated child (same flags + `--test-save-dir`): test mode resolves,
##      the write lands in the isolated directory, production untouched.
##   C. Worker recheck: a write dispatched to the worker after locking is
##      refused at worker time and creates no file.
##   D. Normal-mode child (windowed scene launch, NO automation flags): resolves
##      production with writes unlocked (flags only; it writes nothing).
##   E. Explicit read-only probe (`--allow-production-read`): loads the real
##      profile, writes stay refused, production byte-identical.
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
	_test_normal_mode_flags(before)
	_test_readonly_probe(before)

	var after: Dictionary = _production_fingerprint()
	_check(str(before) == str(after),
		"production save byte-identical across every child (%s)"
		% str(_save_system.call("describe_fingerprint", after)))
	_finish()


# --- A: headless smoke without isolation must fail closed ---------------------

func _test_headless_smoke_locked(before: Dictionary) -> void:
	print("== A: headless smoke boot cannot write production ==")
	# Scene launch with --headless/--quit-after and NO isolation user argument:
	# before the fix this resolved production in normal mode.
	var smoked: Dictionary = _run_scene(SCENE_PROBE, "", PackedStringArray(["--probe-write"]))
	_echo(smoked)
	_check(int(smoked["code"]) == 0, "smoke child exited cleanly (code %d)" % int(smoked["code"]))
	_check(str(smoked["output"]).contains("MODE test_mode=false writes_locked=true"),
		"headless smoke resolves locked-out (no test dir, writes refused)")
	_check(str(smoked["output"]).contains("WRITE accepted=false"),
		"the smoke child's write attempt was refused")
	_check(str(before) == str(_production_fingerprint()),
		"production save unchanged by the smoke boot")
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
	_check(str(before) == str(_production_fingerprint()),
		"production save unchanged by the worker probe")
	print("")


# --- D: normal interactive launch keeps full access (flags only) ----------------

func _test_normal_mode_flags(before: Dictionary) -> void:
	print("== D: normal windowed launch resolves production, unlocked ==")
	# No --headless, no --quit-after, no --script: the shape of an interactive
	# launch. The probe only prints its resolved mode and quits; it writes
	# nothing, so the production fingerprint must not move.
	var child: Dictionary = _run_windowed_scene(SCENE_PROBE)
	_echo(child)
	_check(int(child["code"]) == 0, "normal-mode child exited cleanly (code %d)" % int(child["code"]))
	_check(str(child["output"]).contains("MODE test_mode=false writes_locked=false prod_ro=false"),
		"normal launch is neither test mode nor locked")
	_check(str(child["output"]).contains("path=user://word_quest_save.json"),
		"normal launch resolves the production path")
	_check(str(before) == str(_production_fingerprint()),
		"production save unchanged (probe wrote nothing)")
	print("")


# --- E: explicitly authorized read-only probe -----------------------------------

func _test_readonly_probe(before: Dictionary) -> void:
	print("== E: --allow-production-read loads production, writes refused ==")
	var probed: Dictionary = _run_scene(
		READONLY_SCENE, "", PackedStringArray(["--allow-production-read"]))
	_echo(probed)
	_check(int(probed["code"]) == 0, "read-only child exited cleanly (code %d)" % int(probed["code"]))
	_check(str(probed["output"]).contains("PROBE RESULT: PASS"),
		"the read-only launch loaded the production profile")
	_check(str(before) == str(_production_fingerprint()),
		"production save byte-identical after the read-only probe")
	print("")


# --- helpers ---------------------------------------------------------------------

func _production_fingerprint() -> Dictionary:
	return SaveSystemScript.fingerprint_file(PRODUCTION_PATH)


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


func _run_windowed_scene(scene_path: String) -> Dictionary:
	# Deliberately NO --headless / --quit-after / --script: the interactive shape.
	var args: PackedStringArray = PackedStringArray([
		"--path", ProjectSettings.globalize_path("res://"),
		scene_path,
	])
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
