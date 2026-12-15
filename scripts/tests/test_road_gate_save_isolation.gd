extends SceneTree
## Road-gate save-isolation regression test for WORD QUEST.
##
## The full suite once fingerprinted the production save changing during
## `test_road_block_gate` (5334 -> 5332 bytes). The traced chain showed every
## writer contained by SaveSystem, so this test pins the contract the road-gate
## harness now asserts in-process, in the deferred-checkpoint shape the village
## actually uses while moving:
##
##   * the FINAL resolved save_path (not the requested --test-save-dir) is the
##     guard file under TEST_ROOT, and production is not in use;
##   * a deferred GameState position checkpoint dispatched through
##     save_player_position(..., defer=true) lands only in the sandbox file;
##   * after flush there is no pending write and no recorded write error;
##   * a locked async write is refused instead of queueing (worker re-check);
##   * production_untouched() holds before AND after guard finish().
##
## Run: Godot --headless --path <project> --script \
##     res://scripts/tests/test_road_gate_save_isolation.gd \
##     -- --test-save-dir=user://__test_saves__/road_gate_isolation/local

var _failures: int = 0
var _gs: Node = null
var _ss: Node = null
var _save: TestSaveGuard = null


func _initialize() -> void:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_gs = loop.root.get_node_or_null("GameState") if loop != null else null
	_ss = loop.root.get_node_or_null("SaveSystem") if loop != null else null
	if _gs == null or _ss == null:
		_fail("GameState / SaveSystem autoloads unavailable")
		_finish()
		return
	_save = TestSaveGuard.new("test_road_gate_save_isolation")
	if _save.path.is_empty():
		_fail("save guard could not isolate this run")
		_finish()
		return
	_main.call_deferred()


func _main() -> void:
	print("== road gate save isolation: deferred checkpoint containment ==")
	_check(bool(_ss.call("test_isolated")), "process resolves an isolated test save")
	_check(not bool(_ss.call("uses_production_save")), "process is not on the production save")
	_check(str(_ss.get("save_path")) == _save.path,
		"final resolved save path equals the guard path (%s)" % str(_ss.get("save_path")))
	_check(str(_ss.get("save_path")).begins_with("user://__test_saves__/"),
		"final resolved save path lives under TEST_ROOT")
	print("MODE test_mode=%s writes_locked=%s path=%s" % [
		str(bool(_ss.call("test_isolated"))), str(_ss.get("writes_locked")), str(_ss.get("save_path"))])
	_gs.call("set_profile", "TEST_PLAYER_ONLY", "girl")
	# The village moving-checkpoint shape: deferred async position save.
	var pos: Vector3 = Vector3(3.25, 0.0, -41.5)
	_check(bool(_gs.call("save_player_position", pos, 1.25, "village_world", true)),
		"deferred checkpoint dispatch accepted")
	_check(bool(_ss.call("flush_pending_writes")), "deferred checkpoint flushes cleanly")
	_check(not bool(_ss.call("has_pending_write")), "no pending write after flush")
	_check(str(_ss.call("last_write_error")) == "", "no write error recorded")
	_check(FileAccess.file_exists(_save.path), "checkpoint landed in the sandbox file only")
	_check(bool(_gs.call("load_progress")), "progress reloads from the sandbox")
	var stored: Dictionary = _gs.call("saved_player_position", "village_world")
	_check(not stored.is_empty(), "deferred checkpoint was stored in the sandbox")
	if not stored.is_empty():
		var got: Vector3 = stored.get("position", Vector3.ZERO) as Vector3
		_check(got.is_equal_approx(pos), "deferred checkpoint position matches (%s)" % str(got))
	_check(bool(_ss.call("production_untouched")), "production save unchanged by the deferred checkpoint")
	# Worker containment: a locked async write must be refused, never queued to disk.
	_ss.set("writes_locked", true)
	_check(not bool(_ss.call("write_save_async", {"k": "nope"})),
		"locked async write refused instead of queueing")
	_ss.set("writes_locked", false)
	_check(bool(_ss.call("production_untouched")), "production save unchanged by the locked write attempt")
	_finish()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS %s" % label)
	else:
		_failures += 1
		print("  FAIL %s" % label)


func _fail(label: String) -> void:
	_failures += 1
	print("FAIL: %s" % label)


func _finish() -> void:
	if _ss != null:
		_ss.call("flush_pending_writes")
		if not bool(_ss.call("production_untouched")):
			_failures += 1
			print("  FAIL production save changed during road gate isolation test")
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - road gate save isolation checks.")
		quit(0)
		return
	print("RESULT: FAIL - %d road gate isolation check(s) failed." % _failures)
	quit(1)
