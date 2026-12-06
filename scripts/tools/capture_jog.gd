extends Node
## Visual QA tool for the optional jog gear. Drives the real production VillageWorld.tscn and
## writes sequential frames of the shipped avatar in each of the three ground gears -- walk, jog,
## sprint -- for both learners and from fixed inspection angles.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_jog.tscn
##
## Optional output directory:  ... capture_jog.tscn -- <absolute dir>
##
## The only non-production node is the inspection camera. The world, the player controller and the
## in-engine authored gaits are the shipped ones, so the frames show what a learner sees.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const DEFAULT_OUT_DIR: String = "C:/Maglambing-Word-Quest/build/jog_qa"
const SPAWN: Vector3 = Vector3(0.0, 1.0, 17.0)
const READY_SPREAD: int = 24
const READY_MAX_FRAMES: int = 900
## Views captured per gear. Side shows the contact and heel strike, rear three-quarter shows the
## stride from behind, front three-quarter shows the arms and the knee line.
const VIEWS: Array[String] = ["side", "rear_three_quarter", "front_three_quarter"]
## Frames per view. The jog's cycle is 0.589 s, so six shots at 0.06 s cover 0.36 s: both contacts,
## the flight phase between them, and the swing.
const SHOTS: int = 6
const SHOT_SPACING: float = 0.06
## Each gear is entered from a standstill at the same spawn, so a sprint cannot run the avatar out
## of the captured framing or into the village boundary.
const GEARS: Array[Dictionary] = [
	{"tag": "walk", "jog": false, "sprint": false, "settle": 0.6},
	{"tag": "jog", "jog": true, "sprint": false, "settle": 0.9},
	{"tag": "sprint", "jog": false, "sprint": true, "settle": 1.2},
]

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
	print("capture_jog: wrote %d frames to %s" % [_written, _out_dir])
	get_tree().quit(0 if _written > 0 else 1)


func _capture_character(character_id: String) -> void:
	GameState.reset_progress()
	GameState.set_profile("Review", character_id)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		push_error("capture_jog: cannot load VillageWorld.tscn")
		return
	add_child(_world)
	await _wait_for_world()
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		push_error("capture_jog: no production Player3D")
		_world.queue_free()
		return
	# The village feeds its touch pad into the avatar every frame; the capture drives it directly.
	_world.set_process(false)
	_camera = Camera3D.new()
	_camera.name = "InspectionCamera"
	_camera.fov = 40.0
	_camera.current = true
	add_child(_camera)

	print("")
	print("== %s ==" % character_id.to_upper())
	print("  walk authoring:  %s" % _player.walk_authoring_report())
	print("  jog authoring:   %s" % _jog_report())

	for gear: Dictionary in GEARS:
		await _reset_pose()
		_player.external_walk = false
		_player.external_jog = bool(gear["jog"])
		_player.external_sprint = bool(gear["sprint"])
		_player.external_direction = Vector2(0.0, -1.0)
		await _wait_physics(float(gear["settle"]))
		var tag: String = str(gear["tag"])
		for view: String in VIEWS:
			for shot: int in SHOTS:
				_place_camera(view)
				await _capture("%s_%s_%s_%02d" % [character_id, tag, view, shot])
				await _wait_physics(SHOT_SPACING)
		print("  %-6s clip=%s speed=%.2f m/s playback=%.2fx cycle=%.3f s cadence=%s" % [
			tag, _player.current_clip(), _player.planar_speed(), _player.speed_scale(),
			_player.cycle_seconds(), _player.cadence_report(),
		])

	_player.external_jog = false
	_player.external_sprint = false
	_player.external_direction = Vector2.ZERO
	await _wait_physics(0.6)
	_place_camera("side")
	await _capture("%s_stopped_side_00" % character_id)

	_world.queue_free()
	_world = null
	_player = null
	_camera = null
	await get_tree().process_frame


func _jog_report() -> String:
	var report: Dictionary = _player.jog_authoring() if _player != null else {}
	if report.is_empty():
		return "none (rig kept its own walk)"
	return (
		"stride=%.3f m cycle=%.3f s cadence=%.2f steps/s bob=%.3f m reach=%.0f%% "
		+ "error=%.4f m toe_min=%.4f m"
	) % [
		float(report.get("stride", 0.0)), float(report.get("cycle", 0.0)),
		float(report.get("cadence", 0.0)), float(report.get("bob", 0.0)),
		float(report.get("reach", 0.0)) * 100.0, float(report.get("error", 0.0)),
		float(report.get("toe_min", 0.0)),
	]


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
		"front":
			offset = Vector3(0.0, 1.45, -3.4)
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
	for _frame: int in frames:
		await get_tree().physics_frame


func _capture(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture_jog: no viewport image for %s" % shot_name)
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_jog: cannot write %s" % path)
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
			print("capture_jog: world on screen after %d frames" % frames)
			return
	push_warning("capture_jog: no world frame after %d frames" % READY_MAX_FRAMES)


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
