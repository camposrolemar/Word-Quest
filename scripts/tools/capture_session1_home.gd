extends Node
## DIAGNOSTIC TOOL - captures Session 1's HOME / Word Corner hub from the REAL window.
##
## Not part of the game. The screen is added to the live window viewport and the window
## framebuffer is read back, so each PNG is exactly what a player sees at that window size,
## including the engine's own canvas_items stretch. (Rendering into a SubViewport instead
## would apply UIKit's uniform downscale without the stretch, which reports a tighter layout
## than the running game actually gets.)
##
##   C:\dev\godot\Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_session1_home.tscn
##   ... --resolution 1024x600 scenes/tools/capture_session1_home.tscn
##   ... --resolution 800x600  scenes/tools/capture_session1_home.tscn -- --step1
##
## Output: <project>-review/build/screenshots/session_1_home/, outside res:// on purpose so
## review captures are never imported as game textures. File names carry the real captured
## pixel size, so a run at an unexpected window size cannot be mistaken for another.

const SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home"

## GameState is only read here, but the guard keeps every capture run away from the player's
## real profile no matter what a future edit to this tool does.
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("capture_session1_home")
	DirAccess.make_dir_recursive_absolute(_out_dir)

	var open_step1: bool = OS.get_cmdline_user_args().has("--step1")

	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")
	await get_tree().process_frame

	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(screen)

	# Long enough for the layout to settle and any entry animation to finish.
	for frame: int in 30:
		await get_tree().process_frame

	if open_step1:
		# LEARN now opens the standalone Word Corner screen through SceneRouter. Loading
		# that shipped scene directly keeps this diagnostic tool inside its own process;
		# pressing the hub card would replace the harness scene as it does in the game.
		screen.queue_free()
		screen = (load("res://scenes/ui/WordCornerActivity.tscn") as PackedScene).instantiate() as Control
		get_tree().root.add_child(screen)
		for frame: int in 10:
			await get_tree().process_frame

	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("CAPTURE FAILED: no image")
		get_tree().quit(1)
		return

	var prefix: String = "word_corner_from_hub" if open_step1 else "hub"
	var path: String = "%s/%s_%dx%d.png" % [_out_dir, prefix, image.get_width(), image.get_height()]
	var error: int = image.save_png(path)
	if error == OK:
		print("CAPTURE OK   %s  (%dx%d)" % [path, image.get_width(), image.get_height()])
	else:
		print("CAPTURE FAIL %s  error %d" % [path, error])

	print("CAPTURE DONE")
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)
