extends Node
## Visual QA capture for the Road fallen-tree obstacle in the production VillageWorld.
##
## Writes the views the review asks for, for both learners, plus two detail views:
##   * front_approach     -- what the learner sees walking north along the road
##   * side_west          -- down the road from the west, the trunk lying across it
##   * rear_three_quarter -- from behind the tree, elevated
##   * broken_end         -- the snapped end, close enough to read the wood
##   * roots              -- the exposed root plate
##   * gameplay_camera    -- the real FollowCamera3D, with the HUD visible
##
## MUST run windowed (the headless dummy driver returns an empty viewport).
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_fallen_tree.tscn
## Optional output directory: ... capture_fallen_tree.tscn -- <absolute dir>
##
## The only non-production nodes are the inspection camera and the optional hold that stops the
## village writing its touch pad into the avatar; the world, the obstacle and the follow rig are
## the shipped ones.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const DEFAULT_OUT_DIR: String = "C:/Maglambing-Word-Quest/build/fallen_tree"
## The trunk's line across the road, and where the avatar stands for the gameplay shot.
const TREE_Z: float = -20.0
const APPROACH_Z: float = -15.5
const READY_SPREAD: int = 24
const READY_MAX_FRAMES: int = 900

## Fixed inspection views: [name, camera position, look-at point].
const VIEWS: Array[Dictionary] = [
	{
		"name": "front_approach",
		"camera": Vector3(0.0, 2.4, -12.2),
		"look": Vector3(0.0, 0.9, TREE_Z),
	},
	{
		"name": "front_three_quarter",
		"camera": Vector3(4.6, 2.9, -14.2),
		"look": Vector3(-0.4, 0.9, TREE_Z),
	},
	{
		"name": "side_west",
		"camera": Vector3(-10.5, 2.6, -16.2),
		"look": Vector3(0.0, 0.85, TREE_Z),
	},
	{
		"name": "rear_three_quarter",
		"camera": Vector3(7.6, 3.2, -25.6),
		"look": Vector3(0.0, 0.9, TREE_Z),
	},
	{
		"name": "broken_end",
		"camera": Vector3(7.4, 1.6, -17.2),
		"look": Vector3(4.3, 0.9, TREE_Z),
	},
	{
		"name": "roots",
		"camera": Vector3(-9.0, 2.0, -17.6),
		"look": Vector3(-4.7, 0.85, TREE_Z),
	},
]

var _world: VillageWorld = null
var _player: Player3D = null
var _rig: FollowCamera3D = null
var _camera: Camera3D = null
var _written: int = 0
var _blank: int = 0
var _out_dir: String = DEFAULT_OUT_DIR
var _save: TestSaveGuard = null


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and not str(args[0]).is_empty():
		_out_dir = str(args[0])
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_save = TestSaveGuard.new("capture_fallen_tree")
	_run()


func _run() -> void:
	await get_tree().process_frame
	for character: String in ["boy", "girl"]:
		await _capture_character(character)
	print("capture_fallen_tree: %d written, %d blank, in %s" % [
		_written, _blank, _out_dir,
	])
	_finish(0 if _blank == 0 and _written > 0 else 1)


func _capture_character(character: String) -> void:
	GameState.reset_progress()
	GameState.set_profile("Fallen Tree Review", character)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		push_error("capture_fallen_tree: cannot load VillageWorld.tscn")
		_blank += 1
		return
	add_child(_world)
	await _wait_for_world()
	_player = _world.get_node_or_null("Player") as Player3D
	_rig = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if _player == null or _rig == null:
		push_error("capture_fallen_tree: no Player/CameraRig")
		_blank += 1
		_world.queue_free()
		return
	# The village writes its touch pad into the avatar every frame; the capture drives it directly.
	_world.set_process(false)
	var out_dir: String = "%s/%s" % [_out_dir, character]
	DirAccess.make_dir_recursive_absolute(out_dir)
	print("capture_fallen_tree: capturing '%s' into %s" % [character, out_dir])

	_camera = Camera3D.new()
	_camera.name = "InspectionCamera"
	_camera.fov = 42.0
	add_child(_camera)
	# Hidden for the inspection views and restored for the gameplay shot below: a learner standing
	# on the approach hides the middle of the trunk from every one of those cameras.
	_player.visible = false
	for view: Dictionary in VIEWS:
		_camera.current = true
		_camera.global_position = view["camera"] as Vector3
		_camera.look_at(view["look"] as Vector3, Vector3.UP)
		_player.global_position = Vector3(0.0, 1.0, APPROACH_Z)
		await _frames(4)
		await _capture(out_dir, str(view["name"]))

	# The shipped follow rig, with the shipped HUD, standing where a learner would meet the tree.
	_player.visible = true
	_camera.current = false
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = true
	_player.global_position = Vector3(0.0, 1.0, APPROACH_Z)
	_player.rotation.y = PI
	_rig.call("snap_to_target")
	_rig.follow_paused = true
	await _frames(10)
	await _capture(out_dir, "gameplay_camera")

	if hud != null:
		hud.visible = false
	_rig.follow_paused = false
	remove_child(_camera)
	_camera.queue_free()
	_camera = null
	_world.queue_free()
	_world = null
	_player = null
	_rig = null
	await get_tree().process_frame


func _capture(out_dir: String, shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture_fallen_tree: no viewport image for '%s'" % shot_name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_fallen_tree: cannot write '%s'" % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_fallen_tree: '%s' looks blank (spread %d)" % [shot_name, spread])
		_blank += 1
		return
	print("  wrote %s (%dx%d)" % [path, image.get_width(), image.get_height()])
	_written += 1


func _pixel_spread(image: Image) -> int:
	var low: int = 255
	var high: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				low = mini(low, int(channel * 255.0))
				high = maxi(high, int(channel * 255.0))
	return high - low


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < READY_MAX_FRAMES:
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > READY_SPREAD:
			print("capture_fallen_tree: world on screen after %d frames" % frames)
			return
	push_warning("capture_fallen_tree: no world frame after %d frames" % READY_MAX_FRAMES)


func _finish(code: int) -> void:
	if _save != null and not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(code)
