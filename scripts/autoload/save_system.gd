extends Node
## Lowest-level persistence service for WORD QUEST.
## Owns the save file on disk and nothing else. Depends on no other autoload;
## every other system that needs persistence goes through this.

signal save_written(success: bool)
signal save_loaded(success: bool)

const SAVE_PATH: String = "user://word_quest_save.json"
const SAVE_VERSION: int = 1


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func write_save(payload: Dictionary) -> bool:
	var wrapped: Dictionary = {
		"version": SAVE_VERSION,
		"payload": payload,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("[SaveSystem] Cannot open '%s' for writing (error %d)." % [SAVE_PATH, FileAccess.get_open_error()])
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
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("[SaveSystem] Cannot open '%s' for reading (error %d)." % [SAVE_PATH, FileAccess.get_open_error()])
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
	if version != SAVE_VERSION:
		push_warning("[SaveSystem] Save version %d does not match expected %d. Ignoring it." % [version, SAVE_VERSION])
		save_loaded.emit(false)
		return {}

	var payload: Variant = wrapped.get("payload", {})
	if typeof(payload) != TYPE_DICTIONARY:
		push_error("[SaveSystem] Save payload is malformed. Treating it as absent.")
		save_loaded.emit(false)
		return {}

	save_loaded.emit(true)
	return payload


func delete_save() -> bool:
	if not has_save():
		return true
	var absolute: String = ProjectSettings.globalize_path(SAVE_PATH)
	var err: int = DirAccess.remove_absolute(absolute)
	if err != OK:
		push_error("[SaveSystem] Failed to delete save (error %d)." % err)
		return false
	return true