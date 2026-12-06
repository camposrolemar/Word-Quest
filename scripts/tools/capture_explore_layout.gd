extends Node
## Windowed layout capture of the production Explore scene at the current window size.

const SCREEN: String = "res://scenes/ui/WordCornerExplore.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home/explore_flow"
var _guard: TestSaveGuard = null


func _ready() -> void:
	_guard = TestSaveGuard.new("capture_explore_layout")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(screen)
	get_tree().root.get_viewport().gui_disable_input = true
	for frame: int in 24:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	if image != null:
		var path: String = "%s/layout_%dx%d.png" % [
			_out_dir, image.get_width(), image.get_height()]
		if image.save_png(path) == OK:
			print("CAPTURE OK   %s" % path)
	if not _guard.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)
