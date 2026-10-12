extends Node
## Single entry point for scene transitions in WORD QUEST.
## Validates the target scene exists before committing to the change, so a
## typo produces a clear error instead of a black screen. Knows nothing about
## game state or audio.

signal scene_change_requested(path: String)
signal scene_changed(path: String)
signal scene_change_failed(path: String)

var _pending_path: String = ""
var _is_changing: bool = false


func goto_scene(path: String) -> bool:
	if _is_changing:
		push_warning("[SceneRouter] A scene change is already in progress; ignoring request for '%s'." % path)
		return false

	if not path.begins_with("res://"):
		push_error("[SceneRouter] Scene path must start with 'res://'. Got '%s'." % path)
		scene_change_failed.emit(path)
		return false

	var packed: Resource = ResourceLoader.load(path)
	if packed == null:
		push_error("[SceneRouter] Scene not found: '%s'." % path)
		scene_change_failed.emit(path)
		return false

	if not (packed is PackedScene):
		push_error("[SceneRouter] '%s' is a %s, not a PackedScene." % [path, packed.get_class()])
		scene_change_failed.emit(path)
		return false

	_pending_path = path
	_is_changing = true
	scene_change_requested.emit(path)
	_perform_change.call_deferred()
	return true


func _perform_change() -> void:
	var target: String = _pending_path
	var error: int = get_tree().change_scene_to_file(target)
	_is_changing = false
	_pending_path = ""
	if error != OK:
		push_error("[SceneRouter] Failed to change scene to '%s' (error %d)." % [target, error])
		scene_change_failed.emit(target)
		return
	scene_changed.emit(target)


func is_changing_scene() -> bool:
	return _is_changing


func current_scene_path() -> String:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return ""
	return scene.scene_file_path