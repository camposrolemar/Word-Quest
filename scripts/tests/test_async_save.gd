extends SceneTree
## Background save-writing tests for WORD QUEST (Phase 3.1).
##
## `SaveSystem.write_save_async()` moves only the disk write to a worker thread: the
## payload snapshot and JSON serialization stay on the main thread, generations order
## concurrent writers, and every read path flushes first. These tests pin the contract
## the synchronous path always had, from the other side of the thread boundary:
##
##   * an async write is durable on read (reads flush; flush is also directly callable);
##   * rapid queued writes land in generation order -- the newest payload wins;
##   * a queued older write never overwrites a newer synchronous write;
##   * a synchronous write followed by an async write ends with the async payload;
##   * delete after dispatch stays deleted (no resurrection by a late worker);
##   * GameState's deferred position save round-trips through load_progress();
##   * a failed background write reports failure, records the error, and leaves the
##     previous valid save byte-for-byte intact (atomic temp-file + rename);
##   * a refused (locked) async write returns false instead of queueing.
##
## Run: Godot --headless --path <project> --script res://scripts/tests/test_async_save.gd \
##     -- --test-save-dir=user://__test_saves__/async_save/local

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
	_save = TestSaveGuard.new("test_async_save")
	if _save.path.is_empty():
		_fail("save guard could not isolate this run")
		_finish()
		return
	_main.call_deferred()


func _main() -> void:
	_gs.call("set_profile", "TEST_PLAYER_ONLY", "girl")
	_test_sync_still_works()
	_test_async_readable_and_flushable()
	_test_rapid_dispatches_land_in_order()
	_test_sync_supersedes_queued_async()
	_test_async_after_sync_wins()
	_test_delete_after_dispatch_stays_deleted()
	_test_game_state_deferred_position()
	_test_locked_async_refused()
	_test_failed_write_preserves_previous_save()
	_test_corrupt_main_falls_back_to_bak()
	_finish()


func _test_sync_still_works() -> void:
	print("== A: synchronous write/read unchanged ==")
	_check(bool(_ss.call("write_save", {"k": "sync1"})), "sync write accepted")
	var payload: Dictionary = _ss.call("read_save")
	_check(str(payload.get("k", "")) == "sync1", "sync payload reads back")


func _test_async_readable_and_flushable() -> void:
	print("== B: async write is durable on read and on flush ==")
	_check(bool(_ss.call("write_save_async", {"k": "async1"})), "async write accepted")
	var payload: Dictionary = _ss.call("read_save")
	_check(str(payload.get("k", "")) == "async1",
		"async payload reads back without an explicit flush (read flushes)")
	_check(bool(_ss.call("write_save_async", {"k": "async2"})), "second async accepted")
	_check(bool(_ss.call("flush_pending_writes")), "flush reports success")
	_check(not bool(_ss.call("has_pending_write")), "nothing pending after flush")
	payload = _ss.call("read_save")
	_check(str(payload.get("k", "")) == "async2", "flushed payload reads back")
	_check(str(_ss.call("last_write_error")) == "", "no write error recorded")


func _test_rapid_dispatches_land_in_order() -> void:
	print("== C: rapid queued writes keep generation order ==")
	for i: int in 20:
		_ss.call("write_save_async", {"k": "v%d" % i})
	_check(bool(_ss.call("flush_pending_writes")), "flush after rapid dispatches")
	var payload: Dictionary = _ss.call("read_save")
	_check(str(payload.get("k", "")) == "v19",
		"newest dispatched payload wins (got '%s')" % str(payload.get("k", "")))


func _test_sync_supersedes_queued_async() -> void:
	print("== D: a newer sync write is never overwritten by a queued async ==")
	_ss.call("write_save_async", {"k": "old-async"})
	_check(bool(_ss.call("write_save", {"k": "new-sync"})), "sync write accepted")
	_ss.call("flush_pending_writes")
	var payload: Dictionary = _ss.call("read_save")
	_check(str(payload.get("k", "")) == "new-sync",
		"sync payload survives the older queued async (got '%s')" % str(payload.get("k", "")))


func _test_async_after_sync_wins() -> void:
	print("== E: async after sync lands last ==")
	_ss.call("write_save", {"k": "sync-first"})
	_ss.call("write_save_async", {"k": "async-second"})
	var payload: Dictionary = _ss.call("read_save")
	_check(str(payload.get("k", "")) == "async-second",
		"async payload after sync wins (got '%s')" % str(payload.get("k", "")))


func _test_delete_after_dispatch_stays_deleted() -> void:
	print("== F: delete after dispatch stays deleted ==")
	_ss.call("write_save_async", {"k": "ghost"})
	_check(bool(_ss.call("delete_save")), "delete accepted")
	_check(not bool(_ss.call("has_save")), "no save after delete (no resurrection)")
	_check(not FileAccess.file_exists(_save.path), "save file gone")
	_check(not FileAccess.file_exists(_save.path + ".tmp"), "no temp file left behind")


func _test_game_state_deferred_position() -> void:
	print("== G: GameState deferred position round-trips ==")
	_gs.call("set_profile", "TEST_PLAYER_ONLY", "girl")
	var pos: Vector3 = Vector3(3.25, 0.0, -41.5)
	_check(bool(_gs.call("save_player_position", pos, 1.25, "village_world", true)),
		"deferred position save accepted")
	_check(bool(_gs.call("load_progress")), "progress reloads (load flushes the queue)")
	var stored: Dictionary = _gs.call("saved_player_position", "village_world")
	_check(not stored.is_empty(), "deferred position was stored")
	if not stored.is_empty():
		var got: Vector3 = stored.get("position", Vector3.ZERO) as Vector3
		_check(got.is_equal_approx(pos), "deferred position matches (%s)" % str(got))


func _test_locked_async_refused() -> void:
	print("== H: locked async write is refused, not queued ==")
	_ss.set("writes_locked", true)
	_check(not bool(_ss.call("write_save_async", {"k": "nope"})),
		"async write refused while locked")
	_ss.set("writes_locked", false)


func _test_failed_write_preserves_previous_save() -> void:
	print("== I: failed background write preserves the previous save ==")
	_check(bool(_ss.call("write_save", {"k": "keep-me"})), "seed sync write")
	# Block the save directory with a regular file so temp creation must fail everywhere.
	var blocker: String = _save.dir + "/blocker"
	var f: FileAccess = FileAccess.open(blocker, FileAccess.WRITE)
	if f == null:
		_fail("could not create blocker file for the failure case")
		return
	f.store_string("x")
	f.close()
	_ss.set("save_path", blocker + "/save.json")
	_check(bool(_ss.call("write_save_async", {"k": "doomed"})),
		"async write to a blocked path is accepted (failure is async)")
	_check(not bool(_ss.call("flush_pending_writes")),
		"flush reports the background failure")
	_check(str(_ss.call("last_write_error")) != "", "failure detail recorded")
	_ss.call("use_test_directory", _save.dir)
	var payload: Dictionary = _ss.call("read_save")
	_check(str(payload.get("k", "")) == "keep-me",
		"previous valid save intact after failed async write (got '%s')" % str(payload.get("k", "")))


func _test_corrupt_main_falls_back_to_bak() -> void:
	print("== J: corrupt main save falls back to the .bak copy ==")
	_check(bool(_ss.call("write_save", {"k": "v1"})), "first write (becomes the backup)")
	_check(bool(_ss.call("write_save", {"k": "v2"})), "second write")
	var f: FileAccess = FileAccess.open(_save.path, FileAccess.WRITE)
	if f == null:
		_fail("could not corrupt the main save for the fallback case")
		return
	f.store_string("this is not json{{{")
	f.close()
	var payload: Dictionary = _ss.call("read_save")
	_check(str(payload.get("k", "")) == "v1",
		"backup payload recovered (got '%s')" % str(payload.get("k", "")))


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
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - async save checks.")
		quit(0)
		return
	print("RESULT: FAIL - %d async save check(s) failed." % _failures)
	quit(1)
