extends SceneTree
## TEST-ONLY regression for ChildProcessRunner: a child that finishes, a child
## that fails, and a child that hangs past the timeout must all be reported
## correctly, and only the hung child may be terminated.
##
## Run in isolation:
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
##       --script res://scripts/tests/test_child_timeout.gd `
##       -- --test-save-dir=user://__test_saves__/child_timeout/local

const FIXTURE: String = "res://scripts/tests/fixtures/child_process_fixture.gd"
const SHORT_TIMEOUT_MSEC: int = 3000

var _failures: int = 0


func _initialize() -> void:
	print("== ChildProcessRunner timeout regression ==")
	_test_normal_child()
	_test_nonzero_exit()
	_test_timeout_kills_only_the_hung_child()
	_test_suite_reporting()
	print("")
	if _failures == 0:
		print("RESULT: PASS - normal, failing and hung children are reported correctly.")
	else:
		print("RESULT: FAIL - %d assertion(s) failed." % _failures)
	quit(0 if _failures == 0 else 1)


func _test_normal_child() -> void:
	var result: Dictionary = ChildProcessRunner.run(
		OS.get_executable_path(), _child_args(PackedStringArray(["--exit-code=0"]), "normal"), 120000)
	_check(not bool(result.get("timed_out", true)), "a child that finishes is not reported as timed out")
	_check(int(result.get("code", -999)) == 0,
		"a child that finishes reports exit code 0 (got %d)" % int(result.get("code", -999)))
	_check(str(result.get("output", "")).contains("Godot Engine"), "the child's output is captured")


func _test_nonzero_exit() -> void:
	var result: Dictionary = ChildProcessRunner.run(
		OS.get_executable_path(), _child_args(PackedStringArray(["--exit-code=3"]), "nonzero"), 120000)
	_check(not bool(result.get("timed_out", true)), "a failing child is not reported as timed out")
	_check(int(result.get("code", 0)) == 3,
		"a failing child reports its exit code 3 (got %d)" % int(result.get("code", 0)))


func _test_timeout_kills_only_the_hung_child() -> void:
	# A second, unrelated Godot child that must survive the timeout cleanup.
	var bystander: int = OS.create_process(
		OS.get_executable_path(), _child_args(PackedStringArray(["--hang"]), "bystander"))
	_check(bystander > 0, "the bystander child started (pid %d)" % bystander)
	var started: int = Time.get_ticks_msec()
	var result: Dictionary = ChildProcessRunner.run(
		OS.get_executable_path(), _child_args(PackedStringArray(["--hang"]), "hung"), SHORT_TIMEOUT_MSEC)
	var elapsed: int = Time.get_ticks_msec() - started
	_check(bool(result.get("timed_out", false)), "a hanging child is reported as timed out")
	_check(elapsed >= SHORT_TIMEOUT_MSEC and elapsed < SHORT_TIMEOUT_MSEC + 30000,
		"the timeout fired at the configured limit (elapsed %d ms)" % elapsed)
	var pid: int = int(result.get("pid", -1))
	_check(pid > 0 and not OS.is_process_running(pid), "the hung child (pid %d) was terminated" % pid)
	if bystander > 0:
		_check(OS.is_process_running(bystander), "the unrelated Godot child survived the timeout kill")
		OS.kill(bystander)
	_check(OS.is_process_running(OS.get_process_id()), "this process is still running")


func _test_suite_reporting() -> void:
	var timed: Dictionary = ChildProcessRunner.scene_result(1, true, 0, 3012, 3000, 4242)
	_check(not bool(timed.get("ok", true)), "a timeout is a failure in the suite results")
	var reason: String = str(timed.get("reason", ""))
	_check(reason.begins_with("TIMEOUT") and reason.contains("4242"),
		"the timeout reason names the limit and the terminated pid (%s)" % reason)
	_check(str(ChildProcessRunner.scene_result(0, false, 0).get("reason", "")) == "clean",
		"a clean child keeps its existing 'clean' reason")
	_check(str(ChildProcessRunner.scene_result(7, false, 0).get("reason", "")) == "exit code 7",
		"a nonzero child keeps its existing exit-code reason")
	_check(str(ChildProcessRunner.scene_result(0, false, 2).get("reason", "")) == "2 engine error(s) during the run",
		"engine errors keep their existing reason")


func _child_args(extra: PackedStringArray, tag: String) -> PackedStringArray:
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--script", FIXTURE,
		"--",
		"--test-save-dir=user://__test_saves__/child_timeout/%s" % tag,
	])
	args.append_array(extra)
	return args


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_failures += 1
		print("   FAIL %s" % message)
