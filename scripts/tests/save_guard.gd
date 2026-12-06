class_name TestSaveGuard
extends RefCounted
## One automated run's disposable save directory.
##
## ROOT CAUSE THIS FIXES
## The guard used to be advisory: it repointed `SaveSystem.save_path` at a disposable file in
## its constructor and handed that path *back* in `finish()`. `finish()` ran while the scenes
## under test were still alive, so freeing them (or quitting the tree) ran
## `VillageWorld._exit_tree()`, which saved the test's synthetic profile through the restored
## path -- the player's real save. That is exactly how a QA run renamed the registered learner
## and overwrote their resume point.
##
## Isolation is now decided once, in `SaveSystem._init()`, from the command line, before any
## file is opened. This class only *narrows* that already-isolated path to one suite directory,
## and `finish()` hands the path back to the isolated directory -- never to production.
##
## A guard created in a process with no isolated directory does not fall back to the player's
## profile: it locks the save layer so every read and write is refused. Missing isolation
## therefore fails closed, loudly, before anything can be persisted.
##
## Usage -- construct first, finish on every exit path:
##   var _save: TestSaveGuard = TestSaveGuard.new("test_village_flow")
##   ...
##   if not _save.finish():
##       _failures += 1
##
## Guards nest: `finish()` restores whatever isolated path it inherited, so a guard inside the
## test runner leaves the runner writing to its own directory.
##
## `SaveSystem` is looked up through the running SceneTree rather than named directly. A test
## started with `--script` is compiled before autoload singletons are registered, so naming an
## autoload here would fail to compile exactly the tests this class exists to protect.

const FILE_NAME: String = "word_quest_save.json"

## The suite directory this guard owns: `<isolated dir>/<owner>`.
var dir: String = ""
## The file it writes, inside `dir`.
var path: String = ""

var _system: Node = null
var _inherited_path: String = ""
var _inherited_dir: String = ""
var _inherited_before: Dictionary = {}
var _active: bool = false


func _init(owner: String) -> void:
	_system = _find_save_system()
	if _system == null:
		push_error("save guard: SaveSystem is unavailable, so this run is NOT isolated.")
		return
	if not bool(_system.call("test_isolated")):
		var reason: String = (
			"save guard: '%s' is running without an isolated save directory. Pass "
			% owner
			+ "'-- --test-save-dir=user://__test_saves__/<suite>/<run>' (or "
			+ "--test-save-suite=<suite>). Every save read and write is refused for this run."
		)
		_system.call("lock_writes", reason)
		return
	_inherited_path = str(_system.get("save_path"))
	_inherited_dir = str(_system.get("test_dir"))
	_inherited_before = _measure(_inherited_path)
	dir = "%s/%s" % [str(_system.get("test_dir")), _slug(owner)]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	path = "%s/%s" % [dir, FILE_NAME]
	# Entry-time removal: a run must never inherit the previous run's profile, whether that run
	# passed, failed, or was killed before it could clean up.
	_remove(path)
	if not bool(_system.call("use_test_directory", dir)):
		push_error("save guard: could not move the save into '%s'." % dir)
		dir = ""
		path = ""
		return
	_active = true
	print("save: writing only to '%s' (the player's save is untouched)" % path)


func is_active() -> bool:
	return _active


## Deletes the disposable file, hands `SaveSystem` back to the isolated path it inherited, and
## returns true only when that inherited save is byte-identical to how this run found it.
func finish() -> bool:
	if not _active:
		return false
	_remove(path)
	_active = false
	var restored: bool = false
	if not _inherited_dir.is_empty():
		restored = bool(_system.call("use_test_directory", _inherited_dir))
	if not restored:
		_system.set("save_path", _inherited_path)
	var after: Dictionary = _measure(_inherited_path)
	var unchanged: bool = (
		bool(after.get("exists", false)) == bool(_inherited_before.get("exists", false))
		and int(after.get("size", 0)) == int(_inherited_before.get("size", 0))
		and str(after.get("sha256", "")) == str(_inherited_before.get("sha256", ""))
	)
	if not unchanged:
		push_error(
			"save guard: the save this run inherited ('%s') changed during the run (before=%s after=%s)"
			% [_inherited_path, str(_inherited_before), str(after)]
		)
		return false
	_remove_dir_if_empty(dir)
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
	for bad: String in ["/", "\\", ":", " ", ".", "\t", "\n", "\r", "\""]:
		slug = slug.replace(bad, "_")
	return slug if not slug.is_empty() else "run"


static func _remove(target: String) -> void:
	if target.is_empty() or not FileAccess.file_exists(target):
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(target))


## Removes this guard's own directory once it is empty. A directory that still holds another
## guard's data is left alone, and is never deleted recursively.
static func _remove_dir_if_empty(target: String) -> void:
	if target.is_empty():
		return
	var absolute: String = ProjectSettings.globalize_path(target)
	if not DirAccess.dir_exists_absolute(absolute):
		return
	var folder: DirAccess = DirAccess.open(absolute)
	if folder == null:
		return
	var empty: bool = folder.get_files().is_empty() and folder.get_directories().is_empty()
	folder = null
	if empty:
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
