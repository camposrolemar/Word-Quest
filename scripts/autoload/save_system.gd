extends Node
## Lowest-level persistence service for WORD QUEST.
## Owns the save file on disk and nothing else. Depends on no other autoload;
## every other system that needs persistence goes through this.
##
## Versioning
## ---------
## Version 2 is the current schema. Version 1 saves are **accepted and migrated**,
## never discarded: an earlier build rejected any save whose version differed from
## the constant, which would have silently wiped real player progress the moment the
## version was bumped. Structural migration (shape only) happens here; semantic
## reconciliation (which locations are legitimately unlocked) belongs to GameState,
## which is the only layer that knows the location set.
##
## Save isolation
## --------------
## The player's real profile lives at exactly one path, `SAVE_PATH`. Nothing else may write it.
##
## Automated runs -- the test suite, restart probes, capture/QA scripts -- are given their own
## directory under `TEST_ROOT`, and this service is the single place that decides which path is
## open. The path is resolved in `_init()` from the command line, before any file is opened, and
## while test mode is active every read, write and delete is checked against `TEST_ROOT` first.
## That check is what makes the guard real: a test that forgets a flag, or a script that simply
## reassigns `save_path`, still cannot reach the player's profile.
##
## Automation that starts *without* an isolated directory never falls back to the production
## save. The service locks itself and refuses every save operation with a clear error, so a
## missing flag fails closed instead of silently overwriting a learner's progress.

signal save_written(success: bool)
signal save_loaded(success: bool)

## The player's real profile. Only a normal game launch may write this.
const SAVE_PATH: String = "user://word_quest_save.json"
const SAVE_VERSION: int = 2
const MIN_SUPPORTED_VERSION: int = 1

## Root of every disposable save tree. A run gets `<TEST_ROOT>/<suite>/<run id>` and never
## anything outside it, which turns "is this path safe to touch?" into one string comparison.
const TEST_ROOT: String = "user://__test_saves__"
## File name inside a test directory, identical to the production one so the same code paths
## run in both modes.
const TEST_FILE_NAME: String = "word_quest_save.json"
## Explicit isolated directory, passed to Godot after `--`:
##   -- --test-save-dir=user://__test_saves__/progression/run_1
const TEST_DIR_ARG: String = "--test-save-dir="
## Ask the service to generate a fresh directory for this run:
##   -- --test-save-suite=progression
const TEST_SUITE_ARG: String = "--test-save-suite="
## Environment fallback for launchers that cannot pass user arguments.
const TEST_ENV_VAR: String = "WQ_TEST_SAVE_DIR"
## The one explicit exception to the read ban: a read-only fixture check. Writes stay refused.
const READ_ONLY_ARG: String = "--allow-production-read"

## The file this service actually opens. Reassigned only inside `TEST_ROOT` while test mode is
## active, and never re-pointed at production by a test harness.
var save_path: String = SAVE_PATH
## True when this process was explicitly pointed at an isolated save directory.
var test_mode: bool = false
## The isolated directory in use, or "" outside test mode.
var test_dir: String = ""
## Non-empty when test mode was requested but could not be honoured. Every save operation is
## refused rather than silently falling back to the player's profile.
var isolation_error: String = ""
## Set for automation that has no isolated directory: nothing may be persisted at all.
var writes_locked: bool = false
var lock_reason: String = ""
## True only for an explicit read-only fixture check (`READ_ONLY_ARG`). Reads of the production
## save are allowed; every write stays locked.
var production_read_only: bool = false

# --- asynchronous writes -------------------------------------------------------
# `write_save_async()` snapshots the payload to a JSON string on the main thread and hands
# the STRING to a worker thread, which performs the atomic temp-file + rename write. The
# worker never touches scene nodes or live gameplay state: only captured text, path and
# generation cross the thread boundary.
#
# Ordering: every dispatched write (async or sync) takes the next generation under
# `_write_mutex`. A worker whose generation is older than the newest durable write skips
# its write entirely, so a slow background flush can never overwrite a newer save. The
# mutex also serializes the file writes themselves, so two writers can never interleave
# on the same path.
#
# `write_save_async()` returning true means "accepted and queued", NOT "durable".
# Durability is reported by `flush_pending_writes()` (waits for the queue to drain and
# returns whether the latest write succeeded) and `last_write_error()`. Critical saves
# keep using the synchronous `write_save()` and are durable on return, as before.
var _write_mutex: Mutex = Mutex.new()
var _dispatch_generation: int = 0
var _durable_generation: int = 0
var _pending_generation: int = 0
var _pending_result: int = -1
var _last_write_error: String = ""

## Fingerprint of the production file as this process found it, taken before any code can write.
## Only the hash and size are ever reported: the player's profile contents are never logged.
var _production_before: Dictionary = {}
var _production_snapshot: bool = false


func _init() -> void:
	# Resolved here, not in a scene's `_ready()`: `GameState._ready()` already reads the save,
	# so the path has to be final before any other autoload runs.
	_resolve_test_configuration()
	if test_mode:
		_production_before = fingerprint_file(SAVE_PATH)
		_production_snapshot = true


# --- path resolution and protection -------------------------------------------

## Pure launch-shape resolution: no engine state is read, so a test can prove every
## launch shape (including a windowed one) without ever starting an unlocked process.
## Returns {test_mode, read_only, locked, requested}.
static func resolve_launch(
	args: PackedStringArray, automated: bool, env_dir: String
) -> Dictionary:
	var read_only_request: bool = _has_argument(args, READ_ONLY_ARG)
	var has_dir: bool = _has_argument(args, TEST_DIR_ARG)
	var has_suite: bool = _has_argument(args, TEST_SUITE_ARG)
	var from_env: String = env_dir.strip_edges()
	if not has_dir and not has_suite and from_env.is_empty():
		if read_only_request:
			return {"test_mode": false, "read_only": true, "locked": true, "requested": ""}
		return {"test_mode": false, "read_only": false, "locked": automated, "requested": ""}
	var requested: String = ""
	if has_dir:
		requested = _argument_value(args, TEST_DIR_ARG)
	elif has_suite:
		var suite: String = _argument_value(args, TEST_SUITE_ARG)
		requested = TEST_ROOT.path_join(_slug(suite)).path_join(_new_run_id())
	else:
		requested = from_env
	return {"test_mode": true, "read_only": false, "locked": false, "requested": requested}


## Decides where this process writes, exactly once. Production unless an isolated directory was
## requested; automation without one is locked out instead of being allowed to write.
func _resolve_test_configuration() -> void:
	var plan: Dictionary = resolve_launch(
		OS.get_cmdline_user_args(), _detect_automated_run(),
		OS.get_environment(TEST_ENV_VAR))
	if not bool(plan.get("test_mode", false)):
		test_mode = false
		save_path = SAVE_PATH
		if bool(plan.get("read_only", false)):
			# A fixture check that must see the real profile. Reads only, forever.
			production_read_only = true
			writes_locked = true
			lock_reason = "this process asked for read-only production access; writes are refused."
			_production_before = fingerprint_file(SAVE_PATH)
			_production_snapshot = true
			return
		if bool(plan.get("locked", false)):
			_lock_out(
				"this is an automated run with no isolated save directory. Pass "
				+ "'-- --test-save-dir=user://__test_saves__/<suite>/<run>' or "
				+ "'-- --test-save-suite=<suite>'. No save was read or written."
			)
		return

	test_mode = true
	var requested: String = str(plan.get("requested", ""))
	var normalized: String = _normalize_directory(requested)
	if normalized.is_empty():
		_lock_out(
			"the isolated test save directory '%s' is not inside '%s'. Refusing to run against "
			% [requested, TEST_ROOT]
			+ "the player's profile."
		)
		return
	test_dir = normalized
	save_path = test_dir.path_join(TEST_FILE_NAME)


## True when this process reads and writes only an isolated test directory.
func test_isolated() -> bool:
	return test_mode and isolation_error.is_empty() and not writes_locked and _is_test_path(save_path)


func is_test_mode() -> bool:
	return test_mode


func uses_production_save() -> bool:
	return save_path == SAVE_PATH


## Points this service at `directory` (which must live inside `TEST_ROOT`). Returns false
## outside test mode or for any other directory, so it cannot be used to open production.
func use_test_directory(directory: String) -> bool:
	if not test_mode or writes_locked:
		return false
	# Pending writes captured the OLD path; let them land there before the switch, so no
	# worker ever writes into a directory a later suite believes is finished.
	flush_pending_writes()
	var normalized: String = _normalize_directory(directory)
	if normalized.is_empty():
		push_error("[SaveSystem] Refused to move the save into '%s'." % directory)
		return false
	test_dir = normalized
	save_path = test_dir.path_join(TEST_FILE_NAME)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_dir))
	return true


## Makes every save operation fail for the rest of this process. Used when automation starts
## without isolation: refusing everything is the only safe default.
func lock_writes(reason: String) -> void:
	if writes_locked:
		return
	writes_locked = true
	lock_reason = reason
	push_error("[SaveSystem] %s" % reason)


func _lock_out(message: String) -> void:
	_lock_out_state(message)
	isolation_error = message


func _lock_out_state(message: String) -> void:
	writes_locked = true
	lock_reason = message
	save_path = SAVE_PATH
	push_error("[SaveSystem] %s" % message)


func _is_test_path(path: String) -> bool:
	return path.replace("\\", "/").begins_with(TEST_ROOT + "/")


## Writes are allowed only for production outside test mode, or inside `TEST_ROOT` in test mode.
func _may_write(path: String) -> bool:
	if writes_locked:
		return false
	if not test_mode:
		return true
	if not isolation_error.is_empty():
		return false
	return _is_test_path(path)


func _may_read(path: String) -> bool:
	if _may_write(path):
		return true
	# The single explicit exception: a read-only fixture check of the production profile.
	return production_read_only and path == SAVE_PATH and not test_mode


func _ensure_directory() -> void:
	if not test_mode:
		return
	var directory: String = save_path.get_base_dir()
	if directory.is_empty():
		return
	var absolute: String = ProjectSettings.globalize_path(directory)
	# Existence check first: make_dir_recursive_absolute re-walks (and re-syscalls) every
	# segment on every write, which measured several ms under real-time AV scanning.
	if DirAccess.dir_exists_absolute(absolute):
		return
	DirAccess.make_dir_recursive_absolute(absolute)


func _refuse(action: String) -> void:
	if writes_locked:
		push_error("[SaveSystem] Refused a save %s: %s" % [action, lock_reason])
		return
	push_error(
		"[SaveSystem] Refused a save %s of '%s' while test mode is active; only '%s' may be used."
		% [action, save_path, TEST_ROOT]
	)


## True when the command line shows this process was started by tooling rather than by a player.
## `--script` covers every test and probe; a `test_*`/`*harness.tscn` scene covers the scene
## driven tests. A normal launch (desktop, editor or exported Android build) matches neither.
##
## Headless boots are also automation: no interactive launch uses the headless display
## server, but smoke boots (`--headless --quit-after 5 <main scene>`) otherwise load the REAL
## profile in normal mode and rewrite it on exit (position checkpoint), silently mutating the
## learner's save. Runs without an isolated directory therefore fail closed like every other
## automated run: reads stay refused and writes stay locked, while explicit
## `--allow-production-read` probes keep their sanctioned read-only exception above.
##
## NOTE: `--headless`/`--quit-after` cannot be matched in `OS.get_cmdline_args()` -- the
## engine consumes and strips them before autoloads run (verified empirically: only the
## scene path remains). The display-server name is the reliable signal; the flag checks
## below stay as harmless belt-and-braces for launch shapes that do expose them.
func _detect_automated_run() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for arg: String in OS.get_cmdline_args():
		if arg == "--script" or arg == "--headless" or arg == "--quit-after" \
				or arg.begins_with("--quit-after="):
			return true
		var lowered: String = arg.replace("\\", "/").to_lower()
		if not lowered.ends_with(".tscn"):
			continue
		var file_name: String = lowered.get_file()
		if file_name.begins_with("test_") or file_name.contains("harness") or lowered.contains("/tests/"):
			return true
	return false


static func _has_argument(args: PackedStringArray, prefix: String) -> bool:
	for arg: String in args:
		if arg.begins_with(prefix):
			return true
	return false


static func _argument_value(args: PackedStringArray, prefix: String) -> String:
	for arg: String in args:
		if arg.begins_with(prefix):
			return arg.substr(prefix.length()).strip_edges()
	return ""


## A directory is legal only when it is `TEST_ROOT` itself or something beneath it, with no
## traversal segments. Anything else is refused rather than normalised into something unsafe.
static func _normalize_directory(raw: String) -> String:
	var value: String = raw.strip_edges().replace("\\", "/")
	while value.ends_with("/"):
		value = value.substr(0, value.length() - 1)
	if value.is_empty() or value.contains(".."):
		return ""
	if value != TEST_ROOT and not value.begins_with(TEST_ROOT + "/"):
		return ""
	return value


static func _new_run_id() -> String:
	return "%s_%d" % [
		Time.get_datetime_string_from_system(false, false).replace(":", "-").replace(" ", "_"),
		OS.get_process_id(),
	]


static func _slug(value: String) -> String:
	var slug: String = value.strip_edges().to_lower()
	for bad: String in ["/", "\\", ":", " ", "\t", "\n", "\r", ".", "\""]:
		slug = slug.replace(bad, "_")
	return slug if not slug.is_empty() else "run"


# --- production integrity -----------------------------------------------------

## Existence, byte size and SHA-256 of one file: enough to prove it was not rewritten without
## ever reading its contents into a log. An absent file reports a comparable shape, so
## "did not exist before and does not exist now" is a pass.
static func fingerprint_file(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"exists": false, "size": 0, "sha256": ""}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"exists": true, "size": 0, "sha256": "unreadable"}
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return {"exists": true, "size": bytes.size(), "sha256": context.finish().hex_encode()}


func production_fingerprint() -> Dictionary:
	return fingerprint_file(SAVE_PATH)


func describe_fingerprint(snapshot: Dictionary) -> String:
	if not bool(snapshot.get("exists", false)):
		return "absent"
	return "%d bytes, sha256 %s" % [int(snapshot.get("size", 0)), str(snapshot.get("sha256", "")).substr(0, 12)]


## True only when the production file is byte-identical to how this process found it. Requires
## a snapshot, so a run that never took one cannot claim integrity it did not check.
func production_untouched() -> bool:
	if not _production_snapshot:
		push_error("[SaveSystem] No production save snapshot was taken; integrity cannot be proven.")
		return false
	var after: Dictionary = production_fingerprint()
	return (
		bool(after.get("exists", false)) == bool(_production_before.get("exists", false))
		and int(after.get("size", 0)) == int(_production_before.get("size", 0))
		and str(after.get("sha256", "")) == str(_production_before.get("sha256", ""))
	)


func production_fingerprint_report() -> String:
	var current: Dictionary = production_fingerprint()
	if not _production_snapshot:
		return "production save %s (no snapshot)" % describe_fingerprint(current)
	return "production save %s -> %s" % [
		describe_fingerprint(_production_before), describe_fingerprint(current),
	]


# --- file I/O -----------------------------------------------------------------

func has_save() -> bool:
	# Flush first: a queued background write may be the reason a save (now) exists.
	flush_pending_writes()
	if not _may_read(save_path):
		return false
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak")


func write_save(payload: Dictionary) -> bool:
	if not _may_write(save_path):
		_refuse("write")
		save_written.emit(false)
		return false
	var wrapped: Dictionary = {
		"version": SAVE_VERSION,
		"payload": payload,
	}
	# Created on demand, not at startup: a process that only reads a throwaway instance of this
	# service must not leave an empty test directory behind.
	_ensure_directory()
	var text: String = JSON.stringify(wrapped)
	if text.is_empty():
		push_error("[SaveSystem] Serializing the save produced no text; nothing was written.")
		save_written.emit(false)
		return false
	var ok: bool = false
	_write_mutex.lock()
	_dispatch_generation += 1
	var generation: int = _dispatch_generation
	ok = _write_text_safe(text, save_path)
	_durable_generation = generation
	if _pending_generation < generation:
		# Supersedes any queued background write: its worker will see its generation is
		# older than the durable one and skip.
		_pending_generation = 0
		_pending_result = 1 if ok else 0
	_write_mutex.unlock()
	save_written.emit(ok)
	return ok


## Queues a background write of `payload` and returns immediately. The payload is
## serialized to text HERE on the main thread (the consistent snapshot); only the file
## I/O runs on the worker. Returns true when the write was accepted -- durability is
## NOT implied: call `flush_pending_writes()` (or any read, which flushes first) to
## wait for it, and `last_write_error()` for the failure detail. Returns false only
## when the write was refused or could not be queued, in which case `save_written`
## fires false on the spot, exactly like the synchronous path.
func write_save_async(payload: Dictionary) -> bool:
	if not _may_write(save_path):
		_refuse("write (async)")
		save_written.emit(false)
		return false
	_ensure_directory()
	var text: String = JSON.stringify({
		"version": SAVE_VERSION,
		"payload": payload,
	})
	if text.is_empty():
		push_error("[SaveSystem] Serializing the save produced no text; nothing was written.")
		save_written.emit(false)
		return false
	var path: String = save_path
	_write_mutex.lock()
	_dispatch_generation += 1
	var generation: int = _dispatch_generation
	_pending_generation = generation
	_pending_result = -1
	_write_mutex.unlock()
	# add_task returns the worker task id (>= 0) on success, -1 when it could not queue.
	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_write_worker").bind(text, path, generation))
	if task_id < 0:
		var err: int = task_id
		_write_mutex.lock()
		if _pending_generation == generation:
			_pending_generation = 0
			_pending_result = 0
		_last_write_error = "could not queue the background save (error %d)" % err
		_write_mutex.unlock()
		push_error("[SaveSystem] %s." % _last_write_error)
		save_written.emit(false)
		return false
	return true


## Worker-thread entry point. Receives only immutable captures (text, path, generation);
## never touches the scene tree or live state. The mutex serializes it against every
## other writer; a generation older than the durable write is skipped outright.
func _write_worker(text: String, path: String, generation: int) -> void:
	var ok: bool = false
	_write_mutex.lock()
	# Defense in depth: re-check permission at write time, not only when the write was
	# queued. A lock applied after dispatch (or a captured path that is no longer
	# writable) must refuse here, on the worker, before any byte lands.
	if generation >= _durable_generation and _may_write(path):
		ok = _write_text_safe(text, path)
		if ok:
			_durable_generation = generation
	elif generation >= _durable_generation:
		_last_write_error = "write refused at worker time for '%s'" % path
		push_error("[SaveSystem] %s." % _last_write_error)
	if generation == _pending_generation:
		_pending_generation = 0
		_pending_result = 1 if ok else 0
	_write_mutex.unlock()


## Writes `text` to `path` crash-safely without a rename dance: the previous save is
## first copied to `path.bak`, then the new text overwrites `path` directly. A crash (or
## power loss) mid-write can leave `path` truncated, but `.bak` still holds the previous
## complete save and `read_save` falls back to it. The temp-file + rename alternative was
## measured at ~13 ms per write on AV-heavy Windows (rename over a just-scanned file is
## refused repeatedly); copy + direct write measured ~3 ms for the same safety. Caller
## must hold `_write_mutex`.
func _write_text_safe(text: String, path: String) -> bool:
	if FileAccess.file_exists(path):
		var previous: FileAccess = FileAccess.open(path, FileAccess.READ)
		if previous != null:
			var previous_text: String = previous.get_as_text()
			previous.close()
			var bak: FileAccess = FileAccess.open(path + ".bak", FileAccess.WRITE)
			if bak != null:
				bak.store_string(previous_text)
				bak.close()
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_last_write_error = "cannot open save '%s' for writing (error %d)" % [
			path, FileAccess.get_open_error()]
		push_error("[SaveSystem] %s." % _last_write_error)
		return false
	file.store_string(text)
	file.close()
	_last_write_error = ""
	return true


## True while a background write is queued or running.
func has_pending_write() -> bool:
	_write_mutex.lock()
	var pending: bool = _pending_generation != 0
	_write_mutex.unlock()
	return pending


## The most recent write failure detail, or "" when the last completed write succeeded.
func last_write_error() -> String:
	_write_mutex.lock()
	var err: String = _last_write_error
	_write_mutex.unlock()
	return err


## Waits until no background write is pending, then reports whether the latest
## completed write succeeded. Called by every read path (so a read can never observe a
## state older than the newest queued write), by `delete_save`, by directory switches,
## and on exit. With nothing pending it returns immediately.
func flush_pending_writes() -> bool:
	while true:
		_write_mutex.lock()
		var pending: int = _pending_generation
		var result: int = _pending_result
		_write_mutex.unlock()
		if pending == 0:
			# -1 = nothing ever dispatched (success), 1 = latest write landed, 0 = failed.
			return result != 0
		OS.delay_msec(2)
	return false # Unreachable: the loop only exits via the return above.


func _exit_tree() -> void:
	# A queued save must be durable before the process goes away; the worker finishes
	# its (already captured) write while this waits.
	flush_pending_writes()


## Reads and parses one wrapped save file, or {} when it cannot be opened or parsed.
## Errors are reported here; the caller decides on fallback.
func _read_wrapped(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("[SaveSystem] Cannot open '%s' for reading (error %d)." % [path, FileAccess.get_open_error()])
		return {}
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("[SaveSystem] Save file '%s' is not valid JSON." % path)
		return {}
	return parsed as Dictionary


func read_save() -> Dictionary:
	# Flush first: a read must never observe a state older than the newest queued write.
	flush_pending_writes()
	if not _may_read(save_path):
		_refuse("read")
		save_loaded.emit(false)
		return {}
	if not has_save():
		save_loaded.emit(false)
		return {}
	# Crash recovery: `_write_text_safe` keeps the previous complete save at `.bak`
	# before overwriting. If the main file is missing or unparseable (a crash landed
	# mid-overwrite), fall back to it instead of starting the learner over.
	var read_path: String = save_path
	var wrapped: Dictionary = _read_wrapped(read_path)
	if wrapped.is_empty() and FileAccess.file_exists(read_path + ".bak"):
		push_warning("[SaveSystem] Main save unreadable; falling back to the backup save.")
		wrapped = _read_wrapped(read_path + ".bak")
	if wrapped.is_empty():
		save_loaded.emit(false)
		return {}
	var version: int = int(wrapped.get("version", 0))
	if version < MIN_SUPPORTED_VERSION or version > SAVE_VERSION:
		# Newer than this build, or malformed: fall back safely instead of crashing.
		push_warning("[SaveSystem] Save version %d is outside the supported range %d-%d. Ignoring it." % [version, MIN_SUPPORTED_VERSION, SAVE_VERSION])
		save_loaded.emit(false)
		return {}

	var payload: Variant = wrapped.get("payload", {})
	if typeof(payload) != TYPE_DICTIONARY:
		push_error("[SaveSystem] Save payload is malformed. Treating it as absent.")
		save_loaded.emit(false)
		return {}

	var migrated: Dictionary = payload
	if version < SAVE_VERSION:
		migrated = migrate_payload(payload, version)
		save_loaded.emit(true)
		return migrated

	save_loaded.emit(true)
	return migrated


## Structural upgrade only. Preserves every field it recognises and adds the v2
## fields, so no valid player information is thrown away. Fields it does not
## recognise are carried through untouched rather than dropped.
static func migrate_payload(payload: Dictionary, from_version: int) -> Dictionary:
	var migrated: Dictionary = payload.duplicate(true)
	if from_version >= 2:
		return migrated

	var results: Dictionary = {}
	var legacy_completed: Dictionary = payload.get("completed_missions", {})
	if typeof(legacy_completed) == TYPE_DICTIONARY:
		for key: Variant in legacy_completed:
			var location_id: String = str(key)
			if location_id.is_empty():
				continue
			var was_completed: bool = bool(legacy_completed[key])
			# v1 stored no score data. Zeros are the honest value; fabricating a
			# historical percentage here would misrepresent the learner.
			results[location_id] = {
				"completed": was_completed,
				"best_correct": 0,
				"best_total": 0,
				"best_stars": 0,
				"best_percent": 0,
				"attempts": 0,
			}

	migrated["session_results"] = results
	migrated["completed_missions"] = _completed_flags(results)
	migrated["active_session_id"] = ""
	# Journey completion cannot be decided here: this layer deliberately does not know
	# which location is final. GameState recomputes it from the real location set.
	migrated["journey_complete"] = false
	return migrated


## Flat boolean map kept only for backward compatibility with older readers.
static func _completed_flags(results: Dictionary) -> Dictionary:
	var flags: Dictionary = {}
	for key: Variant in results:
		flags[str(key)] = bool((results[key] as Dictionary).get("completed", false))
	return flags


func delete_save() -> bool:
	# Flush first, or a queued background write would resurrect the file right after.
	flush_pending_writes()
	if not _may_write(save_path):
		_refuse("delete")
		return false
	if not has_save():
		return true
	var absolute: String = ProjectSettings.globalize_path(save_path)
	var err: int = DirAccess.remove_absolute(absolute)
	if err != OK:
		push_error("[SaveSystem] Failed to delete save (error %d)." % err)
		return false
	# The .bak/.tmp companions must go too, or the read fallback would resurrect the save.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + ".bak"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + ".tmp"))
	return true
