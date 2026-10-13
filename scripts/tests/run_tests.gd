extends SceneTree
## WORD QUEST test runner.
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" \
##       --script res://scripts/tests/run_tests.gd
##
## Runs every headless test and exits non-zero if any of them fails.
##
## Two kinds of test live in this project and they need different handling:
##   * SceneTree tests are instantiated as detached MainLoop objects, so their own
##     quit() call is inert and this runner keeps control of the exit code.
##   * Scene-driven tests need a real scene tree and call quit() on it, so they are run
##     as separate Godot processes and their exit codes are collected here.

const GODOT_EXE: String = "C:/dev/godot/Godot.exe"
const PROJECT_PATH: String = "C:/Maglambing-Word-Quest"

## Headless tests: instantiated in-process.
const SCENE_TREE_TESTS: Array = [
	"res://scripts/tests/validate_word_data.gd",
	"res://scripts/tests/test_theme_components.gd",
	"res://scripts/tests/test_progression_chain.gd",
	"res://scripts/tests/test_bypass_rejection.gd",
	"res://scripts/tests/test_replay_best_score.gd",
	"res://scripts/tests/test_save_migration.gd",
	"res://scripts/tests/test_all_sessions_playable.gd",
	"res://scripts/tests/test_content_provenance.gd",
]

## Scene-driven tests: run as separate processes because they quit the live tree.
const SCENE_TESTS: Array = [
	{"name": "test_title_navigation", "scene": "res://scenes/ui/test_navigation_harness.tscn", "frames": 900},
	{"name": "test_village_flow", "scene": "res://scenes/ui/test_village_harness.tscn", "frames": 1800},
]

var _results: Array[Dictionary] = []


func _initialize() -> void:
	print("WORD QUEST - full test suite")
	print("Godot version: %s" % str(Engine.get_version_info()["string"]))
	print("")

	print("==================== HEADLESS TESTS ====================")
	for path: String in SCENE_TREE_TESTS:
		_run_scene_tree_test(path)
	print("")

	print("==================== SCENE TESTS ====================")
	for entry: Dictionary in SCENE_TESTS:
		_run_scene_test(entry)

	_report()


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
	# Instantiated as a detached MainLoop: its own quit() cannot end this runner, and the
	# verdict is read from the failure counter the test maintains itself.
	var instance: SceneTree = script.new() as SceneTree
	if instance == null:
		_record(label, false, "test script is not a SceneTree")
		return
	instance._initialize()
	var failures: int = int(instance.get("_failures"))
	_record(label, failures == 0, "%d failed assertion(s)" % failures)
	instance = null


func _run_scene_test(entry: Dictionary) -> void:
	var label: String = str(entry.get("name", "scene test"))
	var scene: String = str(entry.get("scene", ""))
	var frames: int = int(entry.get("frames", 900))
	print("--- %s (%s)" % [label, scene.get_file()])
	if not ResourceLoader.exists(scene):
		_record(label, false, "scene not found: %s" % scene)
		return
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", PROJECT_PATH,
		"--quit-after", str(frames),
		scene,
	])
	var output: Array = []
	var code: int = OS.execute(GODOT_EXE, args, output, true)
	# Surface any real script errors the child reported.
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	for line: String in combined.split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("RESULT:"):
			print("    %s" % trimmed)
		elif trimmed.contains("SCRIPT ERROR") or trimmed.contains("Parse Error"):
			print("    %s" % trimmed)
	_record(label, code == 0, "exit code %d" % code)


func _record(label: String, passed: bool, detail: String) -> void:
	_results.append({"label": label, "passed": passed, "detail": detail})
	print("    [%s] %s%s" % ["PASS" if passed else "FAIL", label, "" if passed else " - %s" % detail])


func _report() -> void:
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
		print("SUITE RESULT: PASS")
		quit(0)
		return
	print("SUITE RESULT: FAIL")
	quit(1)
