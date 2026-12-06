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

## Decides where this process writes, exactly once. Production unless an isolated directory was
## requested; automation without one is locked out instead of being allowed to write.
func _resolve_test_configuration() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var read_only_request: bool = _has_argument(args, READ_ONLY_ARG)
	var has_dir: bool = _has_argument(args, TEST_DIR_ARG)
	var has_suite: bool = _has_argument(args, TEST_SUITE_ARG)
	var from_env: String = OS.get_environment(TEST_ENV_VAR).strip_edges()

	if not has_dir and not has_suite and from_env.is_empty():
		test_mode = false
		save_path = SAVE_PATH
		if read_only_request:
			# A fixture check that must see the real profile. Reads only, forever.
			production_read_only = true
			writes_locked = true
			lock_reason = "this process asked for read-only production access; writes are refused."
			_production_before = fingerprint_file(SAVE_PATH)
			_production_snapshot = true
			return
		if _detect_automated_run():
			_lock_out(
				"this is an automated run with no isolated save directory. Pass "
				+ "'-- --test-save-dir=user://__test_saves__/<suite>/<run>' or "
				+ "'-- --test-save-suite=<suite>'. No save was read or written."
			)
		return

	test_mode = true
	var requested: String = ""
	if has_dir:
		requested = _argument_value(args, TEST_DIR_ARG)
	elif has_suite:
		var suite: String = _argument_value(args, TEST_SUITE_ARG)
		requested = TEST_ROOT.path_join(_slug(suite)).path_join(_new_run_id())
	else:
		requested = from_env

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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))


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
func _detect_automated_run() -> bool:
	for arg: String in OS.get_cmdline_args():
		if arg == "--script":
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
	if not _may_read(save_path):
		return false
	return FileAccess.file_exists(save_path)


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
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("[SaveSystem] Cannot open '%s' for writing (error %d)." % [save_path, FileAccess.get_open_error()])
		save_written.emit(false)
		return false
	file.store_string(JSON.stringify(wrapped))
	file.close()
	save_written.emit(true)
	return true


func read_save() -> Dictionary:
	if not _may_read(save_path):
		_refuse("read")
		save_loaded.emit(false)
		return {}
	if not has_save():
		save_loaded.emit(false)
		return {}
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		push_error("[SaveSystem] Cannot open '%s' for reading (error %d)." % [save_path, FileAccess.get_open_error()])
		save_loaded.emit(false)
		return {}
	var raw: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("[SaveSystem] Save file is not valid JSON. Treating it as absent.")
		save_loaded.emit(false)
		return {}

	var wrapped: Dictionary = parsed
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
	return true
