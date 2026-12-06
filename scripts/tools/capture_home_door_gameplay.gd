extends SceneTree
## Real-gameplay HOME door proof: normal player movement (Input actions), no teleport for
## approach/opening proof shots. Windowed only.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/world_screens/home_door_gameplay"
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
		push_error("capture_home_door_gameplay: failed to load")
		quit(1)
		return
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_rig = _world.get_node_or_null("CameraRig") as Node3D
	_player = _world.get_node_or_null("Player") as CharacterBody3D
	if _rig == null or _player == null:
		push_error("capture_home_door_gameplay: missing CameraRig or Player")
		quit(1)
		return
	_hide_canvas_layers()
	_run()


func _hide_canvas_layers() -> void:
	for layer: Node in _world.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false


func _door_state() -> int:
	return int(_world.get("_home_door_state"))


func _door_angle_deg() -> float:
	var hinge: Node3D = _world.find_child("HomeDoorHinge", true, false) as Node3D
	return rad_to_deg(hinge.rotation.y) if hinge != null else -1.0


func _log(label: String) -> void:
	var ep: Vector3 = _world.call("_home_door_entrance_point")
	var pp: Vector3 = _player.global_position
	var dist: float = Vector2(pp.x - ep.x, pp.z - ep.z).length()
	print("LOG %s pos=(%.2f,%.2f,%.2f) dist=%.2f state=%d angle=%.1f" % [
		label, pp.x, pp.y, pp.z, dist, _door_state(), _door_angle_deg()
	])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _wait_for_world()
	for _frame: int in 40:
		_hide_canvas_layers()
		await process_frame

	# Ensure normal gameplay control state.
	_player.control_enabled = true
	_player.simulate_physics = true
	_player.velocity = Vector3.ZERO

	# 1. Door closed while player is far away (spawn area).
	_log("SHOT1_BEFORE")
	await _pose_shot_follow("01_door_closed_far")

	# Walk from spawn toward HOME using real input. Spawn is (0,0,17), home entrance ~(8,0,9).
	# Walk diagonally up+right to approach home front yard, then straighten up.
	await _walk_actions([["move_up", 200], ["move_right", 200]])
	_log("AFTER_APPROACH")

	# Steer toward door: get to x~8 then walk up.
	for _i: int in 300:
		if _player.global_position.x < 7.8:
			Input.action_press("move_right")
		elif _player.global_position.x > 8.2:
			Input.action_press("move_left")
		Input.action_press("move_up")
		await process_frame
		Input.action_release("move_up")
		Input.action_release("move_right")
		Input.action_release("move_left")
		_hide_canvas_layers()
		if _door_state() == 1:
			_log("SHOT2_OPENING")
			await _pose_shot_follow("02_door_beginning_open")
			break
	if _door_state() == 0:
		_log("SHOT2_MISSED")
		await _pose_shot_follow("02_door_beginning_open")

	# Continue to steps with door opening/open
	for _i: int in 360:
		if _player.global_position.x < 7.8:
			Input.action_press("move_right")
		elif _player.global_position.x > 8.2:
			Input.action_press("move_left")
		Input.action_press("move_up")
		await process_frame
		Input.action_release("move_up")
		Input.action_release("move_right")
		Input.action_release("move_left")
		_hide_canvas_layers()
		if _door_state() == 2 and _player.global_position.z < 10.5:
			break
	_log("SHOT3_BEFORE")
	await _pose_shot_follow("03_door_fully_open_steps")

	# Walk inside
	for _i: int in 360:
		if _player.global_position.x < 7.8:
			Input.action_press("move_right")
		elif _player.global_position.x > 8.2:
			Input.action_press("move_left")
		Input.action_press("move_up")
		await process_frame
		Input.action_release("move_up")
		Input.action_release("move_right")
		Input.action_release("move_left")
		_hide_canvas_layers()
		if _player.global_position.z < 5.5:
			break
	_log("SHOT4_BEFORE")
	await _pose_shot_follow("04_player_inside")

	# Stay inside, door open
	await create_timer(1.0).timeout
	_log("SHOT5_BEFORE")
	await _pose_shot_follow("05_player_inside_door_open")

	# Walk back outside and away
	for _i: int in 360:
		Input.action_press("move_down")
		await process_frame
		Input.action_release("move_down")
		_hide_canvas_layers()
		if _player.global_position.z > 13.0:
			break
	_log("AFTER_EXIT")

	# Move further away and wait for closing
	for _i: int in 180:
		Input.action_press("move_down")
		await process_frame
		Input.action_release("move_down")
		_hide_canvas_layers()
	await create_timer(2.4).timeout
	_log("SHOT6_BEFORE")
	await _pose_shot_follow("06_door_closing_leaving")

	print("capture_home_door_gameplay: %d written, %d failed." % [_written, _failed])
	quit(0 if _failed == 0 and _written == 6 else 1)


func _walk_actions(actions: Array) -> void:
	# actions: [[action_name, frames], ...] applied simultaneously
	var max_frames: int = 0
	for a in actions:
		max_frames = maxi(max_frames, int(a[1]))
	for i: int in max_frames:
		for a in actions:
			if i < int(a[1]):
				Input.action_press(str(a[0]))
		await process_frame
		for a in actions:
			Input.action_release(str(a[0]))
		_hide_canvas_layers()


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
	push_warning("capture_home_door_gameplay: world never produced a non-uniform frame.")


func _pose_shot_follow(label: String) -> void:
	_log(label)
	var pp: Vector3 = _player.global_position
	var eye: Vector3
	var look: Vector3
	match label:
		"01_door_closed_far":
			eye = Vector3(11.5, 3.2, 14.0)
			look = Vector3(8.0, 1.6, 7.5)
		"02_door_beginning_open":
			eye = Vector3(11.0, 2.8, 13.0)
			look = Vector3(8.0, 1.5, 8.0)
		"03_door_fully_open_steps":
			eye = Vector3(11.0, 2.8, 12.5)
			look = Vector3(8.0, 1.2, 8.5)
		"04_player_inside":
			eye = Vector3(11.5, 3.0, 9.0)
			look = Vector3(8.0, 1.0, 5.5)
		"05_player_inside_door_open":
			eye = Vector3(10.5, 2.6, 8.5)
			look = Vector3(8.0, 1.2, 5.5)
		"06_door_closing_leaving":
			eye = Vector3(11.5, 3.2, 14.0)
			look = Vector3(8.0, 1.6, 7.5)
		_:
			eye = pp + Vector3(3, 3, 4)
			look = pp + Vector3(0, 1, -2)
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
		push_error("capture_home_door_gameplay: no image for %s" % label)
		_failed += 1
		return
	var spread: int = _spread(image)
	if spread <= READY_SPREAD:
		push_error("capture_home_door_gameplay: blank frame for %s (spread %d)" % [label, spread])
		_failed += 1
		return
	var path: String = "%s/%s_%dx%d.png" % [OUT_DIR, label, image.get_width(), image.get_height()]
	if image.save_png(path) != OK:
		push_error("capture_home_door_gameplay: failed to save %s" % path)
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
