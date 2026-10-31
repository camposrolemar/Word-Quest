class_name TestSaveGuard
extends RefCounted
## Keeps one automated run's save writes out of the player's real profile.
##
## Audit finding M4: the test suite and the screenshot tools drive the real `GameState`, and
## `GameState.record_attempt()` autosaves. Running the suite therefore rewrote
## `user://word_quest_save.json`, and `test_save_migration` wrote corrupt fixtures to that same
## path and then deleted it. This guard is the one place that decides where an automated run
## writes: a disposable file under `user://test_saves/`, removed on entry (so a killed run
## cannot make the next one depend on stale data) and again on exit.
##
## The save file this run inherited is only ever *read*, and only to prove it was left alone:
## `finish()` re-measures its size and SHA-256 and compares them with what was there when the
## guard was created. For a standalone test that inherited file is the player's real profile;
## for a test nested inside the runner it is the runner's own disposable file, and the runner's
## guard covers the real one. Nothing here restores, rewrites, or fabricates any profile.
##
## Usage -- construct first, finish on every exit path:
##   var _save: TestSaveGuard = TestSaveGuard.new("test_village_flow")
##   ...
##   if not _save.finish():
##       _failures += 1
##
## Guards nest: `finish()` hands `SaveSystem.save_path` back to whatever it held before, so a
## runner-level guard survives a test that opens its own.
##
## `SaveSystem` is looked up through the running SceneTree rather than named directly. A test
## started with `--script` is compiled before autoload singletons are registered, so naming an
## autoload here would fail to compile exactly the tests this class exists to protect.

## Disposable files live in their own folder so a developer can tell at a glance what is not
## a real profile, and so cleanup can remove the folder once it is empty.
const DIR: String = "user://test_saves"

## The disposable file this run writes. Nothing else may touch it.
var path: String = ""

var _system: Node = null
var _inherited_path: String = ""
var _inherited_before: Dictionary = {}
var _active: bool = false


func _init(owner: String) -> void:
	_system = _find_save_system()
	if _system == null:
		push_error("save guard: SaveSystem is unavailable, so this run is NOT isolated.")
		return
	_inherited_path = str(_system.get("save_path"))
	_inherited_before = _measure(_inherited_path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	path = "%s/%s.json" % [DIR, _slug(owner)]
	# Entry-time removal: a run must never inherit the previous run's profile, whether that
	# run passed, failed, or was killed before it could clean up.
	_remove(path)
	_system.set("save_path", path)
	_active = true


## Deletes the disposable file, hands `SaveSystem` back to its previous path, and returns
## true only when the inherited save file is byte-identical to how this run found it.
func finish() -> bool:
	if not _active:
		return false
	_remove(path)
	_system.set("save_path", _inherited_path)
	_active = false
	var after: Dictionary = _measure(_inherited_path)
	var unchanged: bool = (
		bool(after.get("exists", false)) == bool(_inherited_before.get("exists", false))
		and int(after.get("size", 0)) == int(_inherited_before.get("size", 0))
		and str(after.get("sha256", "")) == str(_inherited_before.get("sha256", ""))
	)
	if not unchanged:
		push_error(
			"save guard: the inherited save '%s' changed during this run (before=%s after=%s)"
			% [_inherited_path, str(_inherited_before), str(after)]
		)
		return false
	_remove_dir_if_empty()
	print("save: inherited save untouched (%s, %d bytes, sha256 %s)" % [
		"present" if bool(after.get("exists", false)) else "absent",
		int(after.get("size", 0)),
		str(after.get("sha256", "")).substr(0, 12),
	])
	return true


static func _find_save_system() -> Node:
	var loop: MainLoop = Engine.get_main_loop()
	if loop == null or not (loop is SceneTree):
		return null
	return (loop as SceneTree).root.get_node_or_null("SaveSystem")


static func _slug(owner: String) -> String:
	var slug: String = owner.strip_edges().to_lower()
	for bad: String in ["/", "\\", ":", " ", ".", "\t"]:
		slug = slug.replace(bad, "_")
	return slug if not slug.is_empty() else "run"


static func _remove(target: String) -> void:
	if target.is_empty() or not FileAccess.file_exists(target):
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(target))


## Removes the shared folder once the last guard has cleaned up. A folder that still holds
## another guard's file is left alone, and a missing folder is not an error.
static func _remove_dir_if_empty() -> void:
	var absolute: String = ProjectSettings.globalize_path(DIR)
	if not DirAccess.dir_exists_absolute(absolute):
		return
	var folder: DirAccess = DirAccess.open(absolute)
	if folder == null:
		return
	if folder.get_files().is_empty() and folder.get_directories().is_empty():
		DirAccess.remove_absolute(absolute)


## Existence, byte size and SHA-256 of one file. An absent file reports a stable, comparable
## shape rather than a null, so "did not exist before and does not exist now" is a pass.
static func _measure(target: String) -> Dictionary:
	if target.is_empty() or not FileAccess.file_exists(target):
		return {"exists": false, "size": 0, "sha256": ""}
	var file: FileAccess = FileAccess.open(target, FileAccess.READ)
	if file == null:
		return {"exists": true, "size": 0, "sha256": "unreadable"}
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return {"exists": true, "size": bytes.size(), "sha256": context.finish().hex_encode()}
