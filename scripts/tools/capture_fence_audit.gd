extends SceneTree
## DIAGNOSTIC TOOL. Captures fence-audit views of the production VillageWorld.
##
##   Godot.exe --path <project> --resolution 1280x720 --script res://scripts/tools/capture_fence_audit.gd -- <out_dir>
##
## Runs windowed; the headless display driver returns blank viewport images.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const SETTLE_FRAMES: int = 30
const SHOT_SETTLE_FRAMES: int = 8

## Each entry is {name, eye, look}. The player is parked out of shot.
const POSES: Array[Dictionary] = [
	{
		"name": "home_yard_overview",
		"eye": Vector3(9.0, 14.0, 20.0),
		"look": Vector3(9.0, 0.0, 8.0),
	},
	{
		"name": "home_yard_front",
		"eye": Vector3(9.0, 3.2, 15.0),
		"look": Vector3(9.0, 1.0, 8.0),
	},
	{
		"name": "store_apron_overview",
		"eye": Vector3(4.0, 13.0, -46.0),
		"look": Vector3(10.0, 0.0, -54.0),
	},
	{
		"name": "store_apron_close",
		"eye": Vector3(3.5, 3.0, -54.0),
		"look": Vector3(10.0, 0.8, -54.0),
	},
	{
		"name": "church_overview",
		"eye": Vector3(-11.0, 17.0, -18.0),
		"look": Vector3(-11.0, 0.0, -34.0),
	},
	{
		"name": "church_south_close",
		"eye": Vector3(-8.0, 3.0, -18.0),
		"look": Vector3(-11.0, 1.2, -31.0),
	},
	{
		"name": "farm_overview",
		"eye": Vector3(-21.0, 22.0, -49.0),
		"look": Vector3(-21.0, 0.0, -67.0),
	},
	{
		"name": "farm_south_close",
		"eye": Vector3(-24.0, 3.2, -52.0),
		"look": Vector3(-24.0, 0.8, -61.0),
	},
	{
		"name": "gym_overview",
		"eye": Vector3(13.0, 21.0, -82.0),
		"look": Vector3(13.0, 0.0, -98.0),
	},
	{
		"name": "gym_south_close",
		"eye": Vector3(9.0, 4.0, -80.0),
		"look": Vector3(12.0, 1.0, -92.0),
	},
	{
		"name": "school_overview",
		"eye": Vector3(11.0, 24.0, -120.0),
		"look": Vector3(11.0, 0.0, -140.0),
	},
	{
		"name": "school_gate_close",
		"eye": Vector3(2.0, 3.2, -121.5),
		"look": Vector3(8.6, 1.0, -128.5),
	},
]

var _out_dir: String = ""
var _viewport: SubViewport = null
var _world: Node3D = null
var _written: int = 0
var _blank: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty() or args[0].strip_edges().is_empty():
		push_error("capture_fence_audit: usage is -- <out_dir>.")
		quit(1)
		return
	_out_dir = ReviewPaths.world_screens() + "/" + args[0].strip_edges().trim_suffix("/")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("capture_fence_audit: cannot load '%s'." % WORLD_SCENE)
		quit(1)
		return
	# An off-screen SubViewport gives a clean 1280x720 frame. Capturing the main window on this
	# machine leaves ghosted HUD/sign text from earlier frames in the buffer, which hides exactly
	# the low fence geometry this tool exists to inspect.
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1280, 720)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_world = packed.instantiate() as Node3D
	_viewport.add_child(_world)
	_run()


func _run() -> void:
	for settle: int in SETTLE_FRAMES:
		await process_frame
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	if rig == null:
		push_error("capture_fence_audit: no CameraRig.")
		quit(1)
		return
	if player != null:
		player.global_position = Vector3(0.0, 1.0, 17.0)
	rig.set("follow_paused", true)
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	# Signpost labels and marker rings are not under review and their transparent quads smear
	# across successive windowed captures. Hide them so the fence geometry reads cleanly.
	_hide_by_class(_world, "Label3D")
	_hide_by_name(_world, "MarkerRing")
	for pose: Dictionary in POSES:
		rig.global_position = pose["eye"]
		rig.look_at(pose["look"], Vector3.UP)
		await _settle_and_write(str(pose["name"]))
	print("capture_fence_audit: %d written, %d blank." % [_written, _blank])
	quit(0 if _blank == 0 and _written == POSES.size() else 1)


func _hide_by_class(node: Node, class_name_text: String) -> void:
	if node.is_class(class_name_text):
		(node as VisualInstance3D).visible = false
	for child: Node in node.get_children():
		_hide_by_class(child, class_name_text)


func _hide_by_name(node: Node, node_name: String) -> void:
	if node.name == node_name:
		(node as VisualInstance3D).visible = false
	for child: Node in node.get_children():
		_hide_by_name(child, node_name)


func _settle_and_write(shot_name: String) -> void:
	for settle: int in SHOT_SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = _viewport.get_texture().get_image()
	if image == null:
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_fence_audit: could not write '%s'." % path)
		_blank += 1
		return
	# A blank buffer still writes a valid PNG, so success is decided by its pixels.
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_fence_audit: '%s' looks blank (channel spread %d)." % [shot_name, spread])
		_blank += 1
		return
	print("capture_fence_audit: wrote %s  (%dx%d, channel spread %d)" % [
		path, image.get_width(), image.get_height(), spread,
	])
	_written += 1


## Difference between the darkest and brightest channel value sampled across the frame.
func _pixel_spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			min_v = mini(min_v, int(colour.r * 255.0))
			min_v = mini(min_v, int(colour.g * 255.0))
			min_v = mini(min_v, int(colour.b * 255.0))
			max_v = maxi(max_v, int(colour.r * 255.0))
			max_v = maxi(max_v, int(colour.g * 255.0))
			max_v = maxi(max_v, int(colour.b * 255.0))
	return max_v - min_v
