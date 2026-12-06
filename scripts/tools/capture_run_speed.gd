extends Node
## Visual QA tool for the 10.0 m/s RUN gait. Drives the real production VillageWorld.tscn and
## writes sequential frames of the shipped avatar sprinting, for both learners and from fixed
## inspection angles. The only non-production node is the inspection camera.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_run_speed.tscn

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const DEFAULT_OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/run_speed"
const SPAWN: Vector3 = Vector3(0.0, 1.0, 17.0)
## Landed height on the road surface; teleporting at SPAWN.y would make the avatar airborne.
const RUN_SPOT: Vector3 = Vector3(0.0, 0.03, 17.0)
const READY_SPREAD: int = 24
const READY_MAX_FRAMES: int = 900
const VIEWS: Array[String] = ["side", "rear_three_quarter", "front_three_quarter"]
## The run cycle at 3.99x is short, so sample tightly across it.
const SHOTS: int = 8
const SHOT_SPACING: float = 0.025

var _world: VillageWorld = null
var _player: Player3D = null
var _camera: Camera3D = null
var _written: int = 0
var _out_dir: String = DEFAULT_OUT_DIR


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and not str(args[0]).is_empty():
		_out_dir = str(args[0])
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run()


func _run() -> void:
	await get_tree().process_frame
	for character_id: String in ["boy", "girl"]:
		await _capture_character(character_id)
	print("capture_run_speed: wrote %d frames to %s" % [_written, _out_dir])
	get_tree().quit(0 if _written > 0 else 1)


func _capture_character(character_id: String) -> void:
	GameState.reset_progress()
	GameState.set_profile("Review", character_id)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		push_error("capture_run_speed: cannot load VillageWorld.tscn")
		return
	add_child(_world)
	await _wait_for_world()
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		push_error("capture_run_speed: no production Player3D")
		_world.queue_free()
		return
	_world.set_process(false)
	_camera = Camera3D.new()
	_camera.name = "InspectionCamera"
	_camera.fov = 40.0
	_camera.current = true
	add_child(_camera)
	await _reset_pose()

	print("")
	print("== %s ==" % character_id.to_upper())
	_player.external_walk = false
	_player.external_jog = false
	_player.external_sprint = true
	_player.external_direction = Vector2(0.0, -1.0)
	await _wait_physics(0.8)
	for view: String in VIEWS:
		for shot: int in SHOTS:
			# Keep the sprint clear of the Day 2 fallen-tree gate during the long capture. Only the
			# position is reset; velocity and the running gait keep advancing untouched.
			_player.global_position = RUN_SPOT
			_place_camera(view)
			await _capture("%s_run_%s_%02d" % [character_id, view, shot])
			await _wait_physics(SHOT_SPACING)
	print("  run: clip=%s speed=%.2f m/s playback=%.2fx cycle=%.3f s" % [
		_player.current_clip(), _player.planar_speed(), _player.speed_scale(),
		_player.cycle_seconds(),
	])
	print("  cadence: %s" % _player.cadence_report())

	_player.external_direction = Vector2.ZERO
	_player.external_sprint = false
	await _wait_physics(0.8)
	_place_camera("side")
	await _capture("%s_run_stopped_side_00" % character_id)
	print("  stopped: clip=%s speed=%.2f" % [_player.current_clip(), _player.planar_speed()])

	_world.queue_free()
	_world = null
	_player = null
	_camera = null
	await get_tree().process_frame


func _reset_pose() -> void:
	_player.global_position = SPAWN
	_player.rotation.y = PI
	_player.velocity = Vector3.ZERO
	_player.external_direction = Vector2.ZERO
	_player.external_walk = false
	_player.external_jog = false
	_player.external_sprint = false
	for frame: int in 90:
		await get_tree().physics_frame
		if frame > 10 and _player.is_on_floor():
			break


func _place_camera(view: String) -> void:
	if _player == null or _camera == null:
		return
	var base: Vector3 = _player.global_position
	var offset: Vector3
	match view:
		"front_three_quarter":
			offset = Vector3(2.4, 1.45, -2.4)
		"side":
			offset = Vector3(3.4, 1.45, 0.0)
		"rear_three_quarter":
			offset = Vector3(2.4, 1.45, 2.4)
		_:
			offset = Vector3(0.0, 1.45, 3.4)
	_camera.global_position = base + offset
	_camera.look_at(base + Vector3(0.0, 0.9, 0.0), Vector3.UP)


func _wait_physics(seconds: float) -> void:
	var frames: int = maxi(1, int(round(seconds * float(Engine.physics_ticks_per_second))))
	for frame: int in frames:
		await get_tree().physics_frame


func _capture(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture_run_speed: no viewport image for %s" % shot_name)
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_run_speed: cannot write %s" % path)
		return
	_written += 1


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < READY_MAX_FRAMES:
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _spread(image) > READY_SPREAD:
			return
	push_warning("capture_run_speed: no world frame after %d frames" % READY_MAX_FRAMES)


func _spread(image: Image) -> int:
	var low: int = 255
	var high: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				low = mini(low, value)
				high = maxi(high, value)
	return high - low
