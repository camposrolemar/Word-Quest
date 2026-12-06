extends SceneTree
## QA capture for HOME front door hinge/swing fix.
## Windowed only: headless dummy driver returns blank viewport textures.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/world_screens/home_door_fix"
const SETTLE_FRAMES: int = 40
const SHOT_FRAMES: int = 8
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
		push_error("capture_home_door_fix: failed to load " + WORLD_SCENE)
		quit(1)
		return
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_rig = _world.get_node_or_null("CameraRig") as Node3D
	_player = _world.get_node_or_null("Player") as CharacterBody3D
	if _rig == null or _player == null:
		push_error("capture_home_door_fix: missing CameraRig or Player")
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
	for _frame: int in SETTLE_FRAMES:
		_hide_canvas_layers()
		await process_frame

	_player.control_enabled = false
	_player.external_direction = Vector2.ZERO
	_player.velocity = Vector3.ZERO

	# 1. Front view with the door open.
	await _pose_player(Vector3(0.0, 1.0, 30.0))
	await _pose_shot("01_front_door_open",
		Vector3(8.0, 2.2, 13.5), Vector3(8.0, 1.6, 7.0))

	# 2. Three-quarter view showing hinge and door thickness.
	await _pose_player(Vector3(0.0, 1.0, 30.0))
	await _pose_shot("02_three_quarter_hinge",
		Vector3(5.2, 2.1, 9.8), Vector3(7.7, 1.3, 6.7))

	# 3. Player approaching the entrance.
	await _pose_player(Vector3(8.0, 0.30, 10.8))
	await _pose_shot("03_player_approaching",
		Vector3(10.8, 2.8, 13.5), Vector3(8.0, 1.0, 9.0))

	# 4. Player passing through the entrance.
	await _pose_player(Vector3(8.0, 0.30, 7.0))
	await _pose_shot("04_player_passing_entrance",
		Vector3(10.5, 2.6, 9.8), Vector3(8.0, 1.0, 6.6))

	# 5. Interior view looking toward the open door.
	await _pose_player(Vector3(8.8, 0.30, 3.8))
	await _pose_shot("05_interior_toward_door",
		Vector3(8.8, 1.7, 3.2), Vector3(8.0, 1.4, 7.2))

	print("capture_home_door_fix: %d written, %d failed." % [_written, _failed])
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
	push_warning("capture_home_door_fix: world never produced a non-uniform frame.")


func _pose_player(pos: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	for _frame: int in 20:
		_hide_canvas_layers()
		await process_frame
	_player.velocity = Vector3.ZERO
	for _frame: int in 10:
		_hide_canvas_layers()
		await process_frame
	print("POSE player=%s" % str(_player.global_position))


func _pose_shot(label: String, eye: Vector3, look: Vector3) -> void:
	_rig.set("follow_paused", true)
	_rig.global_position = eye
	_rig.look_at(look, Vector3.UP)
	await _write(label)


func _write(label: String) -> void:
	_hide_canvas_layers()
	for _frame: int in SHOT_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		push_error("capture_home_door_fix: no image for %s" % label)
		_failed += 1
		return
	var spread: int = _spread(image)
	if spread <= READY_SPREAD:
		push_error("capture_home_door_fix: blank frame for %s (spread %d)" % [label, spread])
		_failed += 1
		return
	var path: String = "%s/%s_%dx%d.png" % [OUT_DIR, label, image.get_width(), image.get_height()]
	if image.save_png(path) != OK:
		push_error("capture_home_door_fix: failed to save %s" % path)
		_failed += 1
		return
	_written += 1
	print("CAPTURE OK   %s  (%dx%d, spread %d) player=%s" % [
		path, image.get_width(), image.get_height(), spread, str(_player.global_position)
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
