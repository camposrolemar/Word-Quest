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

signal save_written(success: bool)
signal save_loaded(success: bool)

const SAVE_PATH: String = "user://word_quest_save.json"
const SAVE_VERSION: int = 2
const MIN_SUPPORTED_VERSION: int = 1

## The file this service reads and writes. Defaults to the player's real profile and is
## only reassigned by a test harness that needs to prove it never touched that profile.
##
## `SAVE_PATH` stays the constant every caller quotes; this is the one path every method
## actually opens, so a harness can point the whole service at `user://..._test.json`
## before its first write and leave the real file byte-identical.
var save_path: String = SAVE_PATH


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func write_save(payload: Dictionary) -> bool:
	var wrapped: Dictionary = {
		"version": SAVE_VERSION,
		"payload": payload,
	}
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
	if not has_save():
		return true
	var absolute: String = ProjectSettings.globalize_path(save_path)
	var err: int = DirAccess.remove_absolute(absolute)
	if err != OK:
		push_error("[SaveSystem] Failed to delete save (error %d)." % err)
		return false
	return true
