extends SceneTree
## QA capture for HOME outward-opening door. Windowed only.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/world_screens/home_door_outward"
const READY_SPREAD: int = 24
const READY_MAX_FRAMES: int = 900

var _world: Node3D = null
var _rig: Node3D = null
var _player: CharacterBody3D = null
var _written: int = 0
var _failed: int = 0

func _initialize() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		quit(1)
		return
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_rig = _world.get_node_or_null("CameraRig") as Node3D
	_player = _world.get_node_or_null("Player") as CharacterBody3D
	if _rig == null or _player == null:
		quit(1)
		return
	_hide_canvas_layers()
	_run()

func _hide_canvas_layers() -> void:
	for layer: Node in _world.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false

func _door_angle_deg() -> float:
	var hinge: Node3D = _world.find_child("HomeDoorHinge", true, false) as Node3D
	return rad_to_deg(hinge.rotation.y) if hinge != null else -999.0

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _wait_for_world()
	for _frame: int in 40:
		_hide_canvas_layers()
		await process_frame
	_player.control_enabled = true
	_player.simulate_physics = true
	_player.velocity = Vector3.ZERO

	# 1. Closed door from outside.
	await _teleport(Vector3(0.0, 1.0, 30.0))
	await create_timer(0.5).timeout
	await _pose_shot("01_closed_outside", Vector3(10.5, 2.6, 13.5), Vector3(8.0, 1.6, 7.2))

	# 2. Door halfway through outward swing (trigger by approach, capture mid-swing).
	await _teleport(Vector3(8.0, 0.3, 12.5))
	await create_timer(0.35).timeout
	await _pose_shot("02_halfway_outward", Vector3(10.8, 2.5, 12.0), Vector3(7.8, 1.4, 7.8))

	# 3. Fully open door from the veranda.
	await _teleport(Vector3(8.0, 0.3, 9.5))
	await create_timer(1.0).timeout
	await _pose_shot("03_fully_open_veranda", Vector3(10.5, 2.4, 11.0), Vector3(7.8, 1.3, 8.2))

	# 4. Player passing through the entrance (real input walk).
	await _teleport(Vector3(8.0, 0.3, 9.5))
	await create_timer(1.0).timeout
	for _i: int in 140:
		Input.action_press("move_up")
		await process_frame
		Input.action_release("move_up")
		_hide_canvas_layers()
	await _pose_shot("04_player_passing_entrance", Vector3(10.8, 2.6, 9.5), Vector3(8.0, 1.0, 6.5))

	# 5. Three-quarter view showing the outward hinge swing.
	await _teleport(Vector3(8.0, 0.3, 9.0))
	await create_timer(0.8).timeout
	await _pose_shot("05_three_quarter_outward", Vector3(5.5, 2.4, 11.5), Vector3(7.8, 1.3, 7.8))

	print("capture_home_door_outward: %d written, %d failed." % [_written, _failed])
	quit(0 if _failed == 0 and _written == 5 else 1)

func _wait_for_world() -> void:
	for _frame: int in READY_MAX_FRAMES:
		_hide_canvas_layers()
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		if image == null:
			continue
		if _spread(image) > READY_SPREAD:
			return

func _teleport(pos: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	for _frame: int in 20:
		_hide_canvas_layers()
		await process_frame
	_player.velocity = Vector3.ZERO

func _pose_shot(label: String, eye: Vector3, look: Vector3) -> void:
	_rig.set("follow_paused", true)
	_rig.global_position = eye
	_rig.look_at(look, Vector3.UP)
	await _write(label)

func _write(label: String) -> void:
	_hide_canvas_layers()
	for _frame: int in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		_failed += 1
		return
	var spread: int = _spread(image)
	if spread <= READY_SPREAD:
		_failed += 1
		print("CAPTURE FAIL %s spread=%d" % [label, spread])
		return
	var path: String = "%s/%s_%dx%d.png" % [OUT_DIR, label, image.get_width(), image.get_height()]
	if image.save_png(path) != OK:
		_failed += 1
		return
	_written += 1
	print("CAPTURE OK   %s  (%dx%d, spread %d) angle=%.1f" % [
		path, image.get_width(), image.get_height(), spread, _door_angle_deg()
	])

func _spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				min_v = mini(min_v, value)
				max_v = maxi(max_v, value)
	return max_v - min_v
