extends SceneTree
## QA capture for HOME automatic proximity door. Windowed only.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/world_screens/home_door_auto"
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
		push_error("capture_home_door_auto: failed to load")
		quit(1)
		return
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_rig = _world.get_node_or_null("CameraRig") as Node3D
	_player = _world.get_node_or_null("Player") as CharacterBody3D
	if _rig == null or _player == null:
		push_error("capture_home_door_auto: missing CameraRig or Player")
		quit(1)
		return
	_hide_canvas_layers()
	_run()


func _hide_canvas_layers() -> void:
	for layer: Node in _world.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _wait_for_world()
	for _frame: int in 40:
		_hide_canvas_layers()
		await process_frame

	_player.control_enabled = false
	_player.external_direction = Vector2.ZERO
	_player.velocity = Vector3.ZERO

	# 1. Door closed with player far away.
	await _teleport(Vector3(0.0, 1.0, 30.0))
	await create_timer(0.5).timeout
	await _pose_shot("01_door_closed_far",
		Vector3(10.5, 2.8, 14.0), Vector3(8.0, 1.6, 7.0))

	# 2. Player approaching and door beginning to open.
	await _teleport(Vector3(8.0, 0.30, 10.5))
	await create_timer(0.18).timeout
	await _pose_shot("02_door_beginning_open",
		Vector3(10.5, 2.8, 13.5), Vector3(8.0, 1.5, 7.5))

	# 3. Door halfway open.
	await _teleport(Vector3(8.0, 0.30, 10.0))
	await create_timer(0.38).timeout
	await _pose_shot("03_door_half_open",
		Vector3(10.2, 2.6, 12.5), Vector3(8.0, 1.5, 7.2))

	# 4. Door fully open with player on veranda.
	await _teleport(Vector3(8.0, 0.30, 9.2))
	await create_timer(1.0).timeout
	await _pose_shot("04_door_fully_open_veranda",
		Vector3(11.0, 2.8, 12.5), Vector3(8.0, 1.2, 8.5))

	# 5. Player inside the house with door open.
	await _teleport(Vector3(8.0, 0.30, 4.8))
	await create_timer(0.5).timeout
	await _pose_shot("05_player_inside_door_open",
		Vector3(10.5, 2.6, 8.5), Vector3(8.0, 1.2, 5.5))

	# 6. Player leaving and door closing.
	await _teleport(Vector3(8.0, 0.30, 9.0))
	await create_timer(1.0).timeout
	await _teleport(Vector3(8.0, 0.30, 20.0))
	await create_timer(2.45).timeout
	await _pose_shot("06_door_closing_leaving",
		Vector3(10.5, 2.8, 14.0), Vector3(8.0, 1.6, 7.0))

	print("capture_home_door_auto: %d written, %d failed." % [_written, _failed])
	quit(0 if _failed == 0 and _written == 6 else 1)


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
	push_warning("capture_home_door_auto: world never produced a non-uniform frame.")


func _teleport(pos: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	for _frame: int in 20:
		_hide_canvas_layers()
		await process_frame
	_player.velocity = Vector3.ZERO
	for _frame: int in 10:
		_hide_canvas_layers()
		await process_frame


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
		push_error("capture_home_door_auto: no image for %s" % label)
		_failed += 1
		return
	var spread: int = _spread(image)
	if spread <= READY_SPREAD:
		push_error("capture_home_door_auto: blank frame for %s (spread %d)" % [label, spread])
		_failed += 1
		return
	var path: String = "%s/%s_%dx%d.png" % [OUT_DIR, label, image.get_width(), image.get_height()]
	if image.save_png(path) != OK:
		push_error("capture_home_door_auto: failed to save %s" % path)
		_failed += 1
		return
	_written += 1
	var hinge: Node3D = _world.find_child("HomeDoorHinge", true, false) as Node3D
	var ang: float = rad_to_deg(hinge.rotation.y) if hinge != null else -1.0
	print("CAPTURE OK   %s  (%dx%d, spread %d) angle=%.1fdeg" % [
		path, image.get_width(), image.get_height(), spread, ang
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
