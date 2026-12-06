extends SceneTree
## QA capture for HOME interior furnishing. Windowed only.
const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/world_screens/home_interior"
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
		print("CAPTURE FAIL %s" % label)
		return
	var path: String = "%s/%s_%dx%d.png" % [OUT_DIR, label, image.get_width(), image.get_height()]
	image.save_png(path)
	_written += 1
	print("CAPTURE OK %s" % path)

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
	_player.control_enabled = false
	_player.velocity = Vector3.ZERO

	# 1. View from entrance looking into the furnished house.
	await _teleport(Vector3(0.0, 1.0, 30.0))
	await _pose_shot("01_entrance_view", Vector3(8.0, 1.7, 8.5), Vector3(8.5, 1.1, 4.0))

	# 2. Wide interior view showing the living room.
	await _teleport(Vector3(10.5, 0.3, 5.5))
	await _pose_shot("02_living_room", Vector3(11.5, 1.9, 2.5), Vector3(6.5, 0.9, 5.0))

	# 3. View showing the dining area.
	await _teleport(Vector3(7.0, 0.3, 5.0))
	await _pose_shot("03_dining_area", Vector3(7.5, 1.9, 6.0), Vector3(10.8, 0.9, 3.2))

	# 4. View showing the kitchen corner.
	await _teleport(Vector3(7.0, 0.3, 4.5))
	await _pose_shot("04_kitchen_corner", Vector3(7.5, 1.8, 4.5), Vector3(10.8, 1.0, 1.8))

	# 5. Normal third-person player view inside the furnished house.
	await _teleport(Vector3(8.5, 0.3, 5.0))
	await _pose_shot("05_third_person_inside", Vector3(8.5, 2.6, 7.2), Vector3(8.5, 0.8, 3.5))

	print("capture_home_interior: %d written, %d failed." % [_written, _failed])
	quit(0 if _failed == 0 and _written == 5 else 1)
