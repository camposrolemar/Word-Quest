extends SceneTree
## WORD QUEST test runner.
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
##       --script res://scripts/tests/run_tests.gd -- --test-save-suite=full
##
## Runs every headless test and exits non-zero if any of them fails.
##
## SAVE ISOLATION
## The player's production profile (`user://word_quest_save.json`) must never be written by
## this process or by any process it starts. `SaveSystem` resolves an isolated directory from
## `--test-save-suite` / `--test-save-dir` in its `_init()`, before any file is opened, and
## refuses every path outside `user://__test_saves__/`. This runner additionally fails closed:
## launched without that argument it prints how to enable isolation and exits before a single
## test runs, so there is no silent fallback to the real save. Each child process is handed the
## same isolated tree, and the production file's fingerprint is compared before and after.
##
## Two kinds of test live in this project and they need different handling:
##   * SceneTree tests are instantiated as detached MainLoop objects, so their own
##     quit() call is inert and this runner keeps control of the exit code.
##   * Scene-driven tests need a real scene tree and call quit() on it, so they are run
##     as separate Godot processes and their exit codes are collected here.

const GODOT_EXE: String = "C:/dev/godot/Godot.exe"
const PROJECT_PATH: String = "C:/Maglambing-Word-Quest"

const SaveSystemScript := preload("res://scripts/autoload/save_system.gd")

## Headless tests: instantiated in-process.
const SCENE_TREE_TESTS: Array = [
	"res://scripts/tests/test_save_isolation.gd",
	"res://scripts/tests/validate_word_data.gd",
	"res://scripts/tests/test_theme_components.gd",
	"res://scripts/tests/test_progression_chain.gd",
	"res://scripts/tests/test_bypass_rejection.gd",
	"res://scripts/tests/test_activity_review_mode.gd",
	"res://scripts/tests/test_replay_best_score.gd",
	"res://scripts/tests/test_save_migration.gd",
	"res://scripts/tests/test_player_position.gd",
	"res://scripts/tests/test_progression_persistence.gd",
	"res://scripts/tests/test_all_sessions_playable.gd",
	"res://scripts/tests/test_content_provenance.gd",
	"res://scripts/tests/test_word_trail_content.gd",
	"res://scripts/tests/test_word_trail_progression.gd",
	"res://scripts/tests/test_days_5_8_content.gd",
	"res://scripts/tests/test_days_5_8_progression.gd",
]

## Scene-driven tests: run as separate processes because they quit the live tree.
const SCENE_TESTS: Array = [
	{"name": "test_title_navigation", "scene": "res://scenes/ui/test_navigation_harness.tscn", "frames": 900},
	{"name": "test_title_input", "scene": "res://scenes/ui/test_title_input_harness.tscn", "frames": 900},
	{"name": "test_character_selection", "scene": "res://scenes/ui/test_character_harness.tscn", "frames": 6000},
	{"name": "test_3d_navigation", "scene": "res://scenes/ui/test_3d_navigation_harness.tscn", "frames": 3000},
	{"name": "test_3d_touch_controls", "scene": "res://scenes/ui/test_3d_touch_harness.tscn", "frames": 3000},
	{"name": "test_3d_camera", "scene": "res://scenes/ui/test_3d_camera_harness.tscn", "frames": 3000},
	{"name": "test_3d_nature_collision", "scene": "res://scenes/ui/test_3d_nature_collision_harness.tscn", "frames": 3000},
	{"name": "test_road_block_gate", "scene": "res://scenes/gameplay/test_road_block_harness.tscn", "frames": 20000},
	{"name": "test_3d_cold_spring_water", "scene": "res://scenes/ui/test_3d_cold_spring_water_harness.tscn", "frames": 6000},
	{"name": "test_3d_fence_layout", "scene": "res://scenes/ui/test_3d_fence_harness.tscn", "frames": 1800},
	{"name": "test_store_display", "scene": "res://scenes/tests/test_store_display_harness.tscn", "frames": 14000},
	{"name": "test_gym_interior", "scene": "res://scenes/tests/test_gym_interior_harness.tscn", "frames": 14000},
	{"name": "test_church", "scene": "res://scenes/tests/test_church_harness.tscn", "frames": 16000},
	{"name": "test_3d_back_navigation", "scene": "res://scenes/ui/test_3d_back_harness.tscn", "frames": 3000},
	{"name": "test_3d_transition_loading", "scene": "res://scenes/ui/test_3d_transition_harness.tscn", "frames": 2400},
	{"name": "test_village_flow", "scene": "res://scenes/ui/test_village_harness.tscn", "frames": 1800},
	{"name": "test_ui_layout", "scene": "res://scenes/ui/test_ui_layout_harness.tscn", "frames": 900},
	{"name": "test_session1_audio", "scene": "res://scenes/ui/test_session1_audio_harness.tscn", "frames": 2400},
	{"name": "test_home_word_corner", "scene": "res://scenes/ui/test_home_word_corner_harness.tscn", "frames": 1200},
	{"name": "test_word_corner_activity", "scene": "res://scenes/ui/test_word_corner_activity_harness.tscn", "frames": 1800},
	{"name": "test_learn_routing", "scene": "res://scenes/ui/test_learn_routing_harness.tscn", "frames": 1800},
	{"name": "test_word_corner_explore", "scene": "res://scenes/ui/test_word_corner_explore_harness.tscn", "frames": 2400},
	{"name": "test_word_corner_simulate", "scene": "res://scenes/ui/test_word_corner_simulate_harness.tscn", "frames": 3600},
	{"name": "test_word_corner_play", "scene": "res://scenes/ui/test_word_corner_play_harness.tscn", "frames": 4200},
	{"name": "test_church_kindness_words", "scene": "res://scenes/tests/test_church_kindness_words_harness.tscn", "frames": 7200},
	{"name": "test_safe_road_word_trail", "scene": "res://scenes/ui/test_safe_road_word_trail_harness.tscn", "frames": 4800},
	{"name": "test_safe_road_explore", "scene": "res://scenes/ui/test_safe_road_explore_harness.tscn", "frames": 4800},
	{"name": "test_safe_road_play", "scene": "res://scenes/ui/test_safe_road_play_harness.tscn", "frames": 7200},
	{"name": "test_church_kindness_play", "scene": "res://scenes/ui/test_church_kindness_play_harness.tscn", "frames": 7200},
	{"name": "test_safe_road_simulate", "scene": "res://scenes/ui/test_safe_road_simulate_harness.tscn", "frames": 7200},
	{"name": "test_day1_activity", "scene": "res://scenes/ui/test_day1_harness.tscn", "frames": 900},
	{"name": "test_word_trail_playthrough", "scene": "res://scenes/tests/WordTrailHarness.tscn", "frames": 12000},
	{"name": "test_activity_return_flow", "scene": "res://scenes/gameplay/prototype/test_return_flow_harness.tscn", "frames": 3000},
	{"name": "test_prototype_playthrough", "scene": "res://scenes/gameplay/prototype/test_playthrough_harness.tscn", "frames": 9000},
	{"name": "test_character_walk", "scene": "res://scenes/ui/test_character_walk_harness.tscn", "frames": 4000},
	{"name": "test_character_walk_states", "scene": "res://scenes/ui/test_character_walk_states_harness.tscn", "frames": 5000},
	{"name": "test_character_jog", "scene": "res://scenes/ui/test_character_jog_harness.tscn", "frames": 6000},
	{"name": "test_foot_alignment", "scene": "res://scenes/ui/test_foot_alignment_harness.tscn", "frames": 6000},
]

var _results: Array[Dictionary] = []
## The isolated directory this run owns: `<TEST_ROOT>/<suite>/<run id>`.
var _run_dir: String = ""
## The runner process itself writes nothing, but it is the one place every in-process test
## passes through: a guard here means a test that forgets its own still writes into this
## directory instead of anywhere else. Tests that open their own guard nest inside this one.
var _save_guard: TestSaveGuard = null


func _initialize() -> void:
	print("WORD QUEST - full test suite")
	print("Godot version: %s" % str(Engine.get_version_info()["string"]))
	var save_system: Node = root.get_node_or_null("SaveSystem")
	if save_system == null:
		_abort("the SaveSystem autoload is unavailable, so no test can be proven isolated.")
		return
	if not bool(save_system.call("test_isolated")):
		_abort(
			"no isolated save directory was supplied, so this run would write the player's "
			+ "production save. Nothing was run and nothing was written."
		)
		return
	_run_dir = str(save_system.get("test_dir"))
	print("save isolation: every write goes to '%s'" % _run_dir)
	_save_guard = TestSaveGuard.new("suite")
	if not _save_guard.is_active():
		_abort("the runner-level save guard could not be created.")
		return
	print("")

	print("==================== HEADLESS TESTS ====================")
	for path: String in SCENE_TREE_TESTS:
		_run_scene_tree_test(path)
	print("")

	print("==================== SCENE TESTS ====================")
	for entry: Dictionary in SCENE_TESTS:
		_run_scene_test(entry)

	_report()


## Isolation is a precondition, not a warning: without it this process exits before it starts.
func _abort(reason: String) -> void:
	print("")
	print("NO TEST-SAVE ISOLATION - refusing to run the suite.")
	print(reason)
	print("")
	print("Enable isolated test mode (nothing is ever written to the player's profile):")
	print(
		"  \"%s\" --headless --path \"%s\" --script res://scripts/tests/run_tests.gd "
		% [GODOT_EXE, PROJECT_PATH] + "-- --test-save-suite=full"
	)
	print(
		"or point the run at one directory: -- --test-save-dir=user://__test_saves__/full/local"
	)
	push_error("run_tests: %s" % reason)
	quit(2)


func _run_scene_tree_test(path: String) -> void:
	var label: String = path.get_file()
	print("--- %s" % label)
	if not ResourceLoader.exists(path):
		_record(label, false, "test file not found")
		return
	var script: Script = load(path)
	if script == null:
		_record(label, false, "test script failed to load")
		return
	# Guard before calling new(): instantiating a script that failed to compile aborts the
	# whole function, which would silently drop this test from the results instead of
	# reporting it as a failure. can_instantiate() answers that safely.
	if not script.can_instantiate():
		_record(label, false, "test script does not compile")
		return
	# Instantiated as a detached MainLoop: its own quit() cannot end this runner, and the
	# verdict is read from the failure counter the test maintains itself.
	var instance: SceneTree = script.new() as SceneTree
	if instance == null:
		_record(label, false, "test script is not a SceneTree")
		return
	if instance.get("_failures") == null:
		# A script that failed to compile still exits 0, so an absent failure counter is
		# treated as a failure rather than silently counted as a pass.
		_record(label, false, "test script did not compile (no _failures counter)")
		return
	instance._initialize()
	var failures: int = int(instance.get("_failures"))
	_record(label, failures == 0, "%d failed assertion(s)" % failures)
	# A detached SceneTree is an Object, not a RefCounted Node: dropping the local reference
	# leaks its root Window, two worlds, multiplayer interfaces and resource cache at exit.
	# Free it explicitly so the runner's own shutdown is clean.
	instance.free()


func _run_scene_test(entry: Dictionary) -> void:
	var label: String = str(entry.get("name", "scene test"))
	var scene: String = str(entry.get("scene", ""))
	var frames: int = int(entry.get("frames", 900))
	print("--- %s (%s)" % [label, scene.get_file()])
	if not ResourceLoader.exists(scene):
		_record(label, false, "scene not found: %s" % scene)
		return
	# Same isolated tree, one sub-directory per child, so a child can never resolve the
	# production save even if its own harness script forgets to create a guard.
	var child_dir: String = "%s/%s" % [_run_dir, label]
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", PROJECT_PATH,
		"--quit-after", str(frames),
		scene,
		"--",
		"--test-save-dir=%s" % child_dir,
	])
	var output: Array = []
	var code: int = OS.execute(GODOT_EXE, args, output, true)
	# Godot exits 0 even when a script failed to compile, so the exit code alone is not
	# enough. Scan the child's output for engine errors as well, otherwise a broken
	# build would be reported as a passing suite.
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	var script_errors: int = 0
	var result_line: String = ""
	for line: String in combined.split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.contains("SCRIPT ERROR") or trimmed.contains("Parse Error") or trimmed.contains("Failed to load script"):
			script_errors += 1
			print("    %s" % trimmed)
		elif trimmed.begins_with("RESULT:"):
			result_line = trimmed
	if not result_line.is_empty():
		print("    %s" % result_line)
	if code != 0 or script_errors > 0 or result_line.contains("FAIL"):
		print("    --- child output ---")
		print(combined)
		print("    --- end child output ---")

	if code != 0:
		_record(label, false, "exit code %d" % code)
		return
	if script_errors > 0:
		_record(label, false, "%d engine error(s) during the run" % script_errors)
		return
	_record(label, true, "clean")


func _record(label: String, passed: bool, detail: String) -> void:
	_results.append({"label": label, "passed": passed, "detail": detail})
	print("    [%s] %s%s" % ["PASS" if passed else "FAIL", label, "" if passed else " - %s" % detail])


func _report() -> void:
	var save_system: Node = root.get_node_or_null("SaveSystem")
	if _save_guard != null:
		var untouched: bool = _save_guard.finish()
		_record(
			"save_isolation",
			untouched,
			"clean" if untouched else "the save this run inherited changed during the run"
		)
	if save_system != null:
		# PHASE 7: the production file is re-measured after every test and must be identical.
		var production_ok: bool = bool(save_system.call("production_untouched"))
		print("   %s" % str(save_system.call("production_fingerprint_report")))
		_record(
			"production_save_integrity",
			production_ok,
			"clean" if production_ok else "the player's production save changed during this run"
		)
	var passed: int = 0
	var failed: int = 0
	print("")
	print("==================== SUMMARY ====================")
	for entry: Dictionary in _results:
		if bool(entry["passed"]):
			passed += 1
		else:
			failed += 1
			print("   FAILED: %s (%s)" % [entry["label"], entry["detail"]])
	print("   %d test(s) run, %d passed, %d failed" % [_results.size(), passed, failed])
	print("")
	if failed == 0:
		_remove_run_directory()
		print("SUITE RESULT: PASS")
		quit(0)
		return
	print("   isolated test data kept for debugging: %s" % _run_dir)
	print("SUITE RESULT: FAIL")
	quit(1)


## Deletes only this run's own directory, and only after a green suite. A failed run keeps its
## data for debugging. The parent `user://__test_saves__/` is never removed.
func _remove_run_directory() -> void:
	if _run_dir.is_empty() or _run_dir == SaveSystemScript.TEST_ROOT:
		return
	_remove_tree(_run_dir)


func _remove_tree(target: String) -> void:
	if target.is_empty() or not target.begins_with(SaveSystemScript.TEST_ROOT + "/"):
		return
	var absolute: String = ProjectSettings.globalize_path(target)
	if not DirAccess.dir_exists_absolute(absolute):
		return
	var sub_dirs: Array[String] = []
	var files: Array[String] = []
	var folder: DirAccess = DirAccess.open(absolute)
	if folder != null:
		for sub: String in folder.get_directories():
			sub_dirs.append(sub)
		for file_name: String in folder.get_files():
			files.append(file_name)
		folder = null
	for sub: String in sub_dirs:
		_remove_tree("%s/%s" % [target, sub])
	for file_name: String in files:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/%s" % [target, file_name]))
	DirAccess.remove_absolute(absolute)
