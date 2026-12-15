extends Node
## DIAGNOSTIC TOOL HELPER - survives a SceneRouter scene change to capture
## the direct-entry result.
##
## Added to the tree root (not under the current scene) by
## capture_school_word_play.gd before it opens WordTrailSession with
## entry_view="step4". The router's scene change frees the capture tool
## scene but not this root child, so this node waits for the dedicated
## SchoolWordPlay screen, screenshots it at desktop and 800x360 landscape,
## and quits. Not part of the game.

var out_dir: String = ""
var _shots: int = 0


func _ready() -> void:
	_capture_when_ready()


func _capture_when_ready() -> void:
	var target: Node = null
	for _frame: int in 3600:
		target = _find_play_screen(get_tree().root)
		if target != null:
			break
		await get_tree().process_frame
	if target == null:
		push_error("capture direct-entry: SchoolWordPlay never appeared")
		get_tree().quit(3)
		return
	for _frame: int in 30:
		await get_tree().process_frame
	await _shot("direct_entry_1280x720")
	get_window().size = Vector2i(800, 360)
	for _frame: int in 30:
		await get_tree().process_frame
	await _shot("direct_entry_800x360")
	print("CAPTURE DIRECT-ENTRY DONE - %d screenshot(s)" % _shots)
	get_tree().quit(0)


func _find_play_screen(node: Node) -> Node:
	if node.scene_file_path == "res://scenes/ui/SchoolWordPlay.tscn":
		return node
	for child: Node in node.get_children():
		var found: Node = _find_play_screen(child)
		if found != null:
			return found
	return null


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture direct-entry: no framebuffer image for %s" % tag)
		return
	var size: Vector2i = image.get_size()
	var path: String = "%s/%s_%dx%d.png" % [out_dir, tag, size.x, size.y]
	var status: int = image.save_png(path)
	if status != OK:
		push_error("capture direct-entry: could not save %s (error %d)" % [path, status])
		return
	_shots += 1
	print("  shot %s" % path)
