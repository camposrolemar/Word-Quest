extends Node
## DIAGNOSTIC TOOL — captures the separate title-screen mockup, never the production scene.
##
## Run it windowed at each review size:
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 scenes/tools/capture_title_preview.tscn
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 854x480 scenes/tools/capture_title_preview.tscn
##
## The PNG is written outside res:// through ReviewPaths, so it is never imported as a
## texture. Existing files are never overwritten: a numeric suffix is added when needed.

const PREVIEW_SCENE: String = "res://scenes/preview/TitleScreenPreview.tscn"
const BASE_NAME: String = "title_redesign_preview_v2"

var _out_dir: String = ReviewPaths.build_screenshots() + "/"


func _ready() -> void:
	# The capture scene's own _ready() runs while the root window is still setting up its
	# children, so add_child() on the root would fail with "Parent node is busy". Yield one
	# frame first, exactly as the production capture tool does.
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(_out_dir)

	var scene_path: String = PREVIEW_SCENE
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--scene="):
			scene_path = argument.substr(8)
			break

	var screen: Node = load(scene_path).instantiate()
	get_tree().root.add_child(screen)

	# Long enough for the preview's title/action fade to finish, so the capture is the
	# settled composition rather than a translucent frame of the intro.
	for frame: int in 55:
		await get_tree().process_frame

	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		push_error("TITLE PREVIEW CAPTURE FAILED: no image from the root viewport")
		screen.queue_free()
		get_tree().quit(1)
		return

	var shot_w: int = image.get_width()
	var shot_h: int = image.get_height()
	var path: String = _unique_path("%s_%dx%d" % [BASE_NAME, shot_w, shot_h])
	var error: int = image.save_png(path)
	if error == OK:
		print("TITLE PREVIEW OK   %s  (%dx%d)" % [path, shot_w, shot_h])
	else:
		push_error("TITLE PREVIEW FAIL %s  error %d" % [path, error])

	screen.queue_free()
	get_tree().quit(0 if error == OK else 1)


## Never overwrites an existing review screenshot, including a previous run of this tool.
func _unique_path(stem: String) -> String:
	var candidate: String = "%s%s.png" % [_out_dir, stem]
	if not FileAccess.file_exists(candidate):
		return candidate
	var index: int = 2
	while true:
		candidate = "%s%s_%d.png" % [_out_dir, stem, index]
		if not FileAccess.file_exists(candidate):
			return candidate
		index += 1
	return candidate
