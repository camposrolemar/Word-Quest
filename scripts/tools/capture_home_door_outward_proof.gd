extends SceneTree
## Clear visual proof: door swings outward (+Z, toward veranda). Windowed only.
const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/world_screens/home_door_outward_proof"
const READY_SPREAD: int = 24
const READY_MAX_FRAMES: int = 900
var _world: Node3D
var _rig: Node3D
var _player: CharacterBody3D
var _written: int = 0
var _failed: int = 0

func _initialize() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_rig = _world.get_node_or_null("CameraRig") as Node3D
	_player = _world.get_node_or_null("Player") as CharacterBody3D
	_hide_canvas_layers()
	_run()

func _hide_canvas_layers() -> void:
	for layer: Node in _world.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false

func _door_angle_deg() -> float:
	var hinge: Node3D = _world.find_child("HomeDoorHinge", true, false) as Node3D
	return rad_to_deg(hinge.rotation.y) if hinge != null else -999.0

func _wait_for_world() -> void:
	for _frame: int in READY_MAX_FRAMES:
		_hide_canvas_layers()
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		if image != null and _spread(image) > READY_SPREAD:
			return

func _teleport(pos: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	for _frame: int in 20:
		_hide_canvas_layers()
		await process_frame
	_player.velocity = Vector3.ZERO

func _write(label: String) -> void:
	_hide_canvas_layers()
	for _frame: int in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null or _spread(image) <= READY_SPREAD:
		_failed += 1
		return
	var path: String = "%s/%s_%dx%d.png" % [OUT_DIR, label, image.get_width(), image.get_height()]
	image.save_png(path)
	_written += 1
	print("CAPTURE OK %s angle=%.1f" % [path, _door_angle_deg()])

func _pose_shot(label: String, eye: Vector3, look: Vector3) -> void:
	_rig.set("follow_paused", true)
	_rig.global_position = eye
	_rig.look_at(look, Vector3.UP)
	await _write(label)

func _spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var c: Color = image.get_pixel(x, y)
			for ch: float in [c.r, c.g, c.b]:
				var v: int = int(ch * 255.0)
				min_v = mini(min_v, v)
				max_v = maxi(max_v, v)
	return max_v - min_v

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _wait_for_world()
	for _i: int in 40:
		_hide_canvas_layers()
		await process_frame
	_player.control_enabled = true
	_player.simulate_physics = true

	# 1 Closed - outside view showing wall at z=7, veranda at +Z
	await _teleport(Vector3(0.0, 1.0, 30.0))
	await create_timer(0.5).timeout
	await _pose_shot("01_closed_outside", Vector3(11.0, 2.8, 13.5), Vector3(8.0, 1.5, 7.0))

	# 2 Beginning open - from side so swing direction is clear
	await _teleport(Vector3(0.0, 1.0, 30.0))
	await create_timer(1.5).timeout
	_player.global_position = Vector3(8.0, 0.3, 12.5)
	_player.velocity = Vector3.ZERO
	for _f: int in 8:
		_hide_canvas_layers()
		await process_frame
	await _pose_shot("02_beginning_open_side", Vector3(12.5, 2.2, 9.5), Vector3(7.8, 1.2, 7.5))

	# 3 Halfway open - top-side view clearly showing leaf moving to +Z (veranda)
	await _teleport(Vector3(0.0, 1.0, 30.0))
	await create_timer(1.5).timeout
	_player.global_position = Vector3(8.0, 0.3, 12.0)
	_player.velocity = Vector3.ZERO
	for _f: int in 18:
		_hide_canvas_layers()
		await process_frame
	await _pose_shot("03_halfway_topside", Vector3(11.0, 4.5, 10.5), Vector3(8.0, 1.0, 7.5))

	# 4 Fully open from outside - leaf should be on veranda (+Z) side
	await _teleport(Vector3(8.0, 0.3, 9.5))
	await create_timer(1.0).timeout
	await _pose_shot("04_fully_open_outside", Vector3(11.0, 2.8, 13.0), Vector3(8.0, 1.4, 7.5))

	# 5 Fully open from veranda - door leaf rests on exterior/veranda side
	await _teleport(Vector3(8.0, 0.3, 9.5))
	await create_timer(0.5).timeout
	await _pose_shot("05_fully_open_veranda", Vector3(10.5, 2.2, 10.5), Vector3(7.8, 1.2, 7.8))

	# 6 Player passing through entrance (real input)
	await _teleport(Vector3(8.0, 0.3, 9.5))
	await create_timer(1.0).timeout
	for _i: int in 160:
		Input.action_press("move_up")
		await process_frame
		Input.action_release("move_up")
		_hide_canvas_layers()
	await _pose_shot("06_player_passing", Vector3(11.0, 2.6, 9.5), Vector3(8.0, 1.0, 6.5))

	print("capture_home_door_outward_proof: %d written, %d failed." % [_written, _failed])
	quit(0 if _failed == 0 and _written == 6 else 1)
