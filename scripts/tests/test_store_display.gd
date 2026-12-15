extends Node
## TEST-ONLY. The Sari-Sari Store's outdoor merchandise stand in the production village.
##
## Proves the table that used to stand across the entrance now sits in the south display row,
## carries a collider matching its visible footprint, blocks the learner walking into it, and
## leaves both the marker approach and the doorway passable for Boy and Girl.
##
##   Godot --headless --path <project> --quit-after 8000 \
##     scenes/tests/test_store_display_harness.tscn

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const STAND_X: float = 6.8
const STAND_Z: float = -50.9

var _world: Node3D = null
var _player: Player3D = null
var _save: TestSaveGuard = null
var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_store_display")
	ActivityReviewMode.set_test_override(false)
	GameState.reset_progress()
	print("== store display: production scene ==")
	for character: String in ["boy", "girl"]:
		await _scenario(character)
	_finish()


func _scenario(character: String) -> void:
	GameState.set_profile("Store Display Test", character)
	if _world != null and is_instance_valid(_world):
		_world.free()
	_world = load(WORLD_SCENE).instantiate() as Node3D
	add_child(_world)
	for _i in 20:
		await get_tree().process_frame
	_player = _world.get_node_or_null("Player") as Player3D
	var body: StaticBody3D = _world.get_node_or_null("Store/StoreBody") as StaticBody3D
	_check(_player != null and body != null, "%s: production Player and StoreBody exist" % character)
	if _player == null or body == null:
		return
	var collider: CollisionShape3D = body.get_node_or_null("MerchandiseStandCollider") as CollisionShape3D
	_check(collider != null, "%s: merchandise stand has a collider" % character)
	if collider == null:
		return
	var box: BoxShape3D = collider.shape as BoxShape3D
	_check(box != null and box.size == Vector3(1.80, 0.66, 1.60),
		"%s: collider matches the table footprint (%s)" % [character, box.size if box != null else Vector3.ZERO])
	_check(not collider.disabled, "%s: the stand collider is active" % character)
	_check(collider.global_position.distance_to(Vector3(STAND_X, 0.33, STAND_Z)) < 0.05,
		"%s: stand sits in the south row, clear of the doorway (%s)" % [
			character, collider.global_position])

	# Each fixed furniture item has one named box of the right size at its visible footprint.
	_check_collider(body, "ProduceCounterCollider", Vector3(8.4, 0.45, -52.2), Vector3(1.40, 0.90, 1.20), character)
	_check_collider(body, "ServingCounterCollider", Vector3(10.2, 0.54, -52.0), Vector3(1.05, 1.08, 2.30), character)
	_check_collider(body, "EssentialsShelfCollider", Vector3(10.35, 0.72, -56.0), Vector3(0.70, 1.44, 1.45), character)
	_check_collider(body, "StoreStoolCollider", Vector3(9.0, 0.25, -53.1), Vector3(0.52, 0.50, 0.52), character)

	# Walking east into the table must stop at its west face minus the capsule radius.
	var blocked_x: float = (await _walk(Vector3(4.8, 1.0, STAND_Z), "move_right", 700)).x
	_check(blocked_x <= 5.60,
		"%s: the learner cannot walk through the display table (x=%.2f)" % [character, blocked_x])

	# The produce table, wooden shelf and stool must stop the learner at their visible faces.
	var produce_x: float = (await _walk(Vector3(6.5, 1.0, -52.2), "move_right", 700)).x
	_check(produce_x <= 7.40 and produce_x >= 6.90,
		"%s: the produce table blocks the learner (x=%.2f)" % [character, produce_x])
	# Movement is camera-relative to the ACTIVE camera basis (Store framing skews it via
	# look_offset), so a keyboard-right drive now travels along the skewed screen-right
	# and slides around the shelf corner. Drive the real pad with the inverse-basis
	# vector for pure world +X instead, straight into the shelf's west face. Stand at
	# the approach first so the framing's smoothed look offset has converged.
	_player.global_position = Vector3(9.0, 1.0, -56.0)
	_player.velocity = Vector3.ZERO
	for _i in 150:
		await get_tree().process_frame
	var cam: Camera3D = _world.get_viewport().get_camera_3d()
	var cam_right: Vector3 = Vector3.RIGHT
	var cam_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
	if cam != null:
		cam_right = cam.global_transform.basis.x
		cam_right.y = 0.0
		cam_right = cam_right.normalized()
		cam_fwd = -cam.global_transform.basis.z
		cam_fwd.y = 0.0
		cam_fwd = cam_fwd.normalized()
	var pad_dir: Vector2 = Vector2(cam_right.x, -cam_fwd.x)
	var pad: Control = _world.get_node_or_null("HUD/HUDRoot/TouchPad") as Control
	var shelf_x: float = 0.0
	if pad != null:
		var pad_centre: Vector2 = pad.get_global_rect().get_center()
		var pad_radius: float = float(pad.get("radius"))
		var press_pos: Vector2 = pad_centre + pad_dir * pad_radius * 0.5
		var press: InputEventScreenTouch = InputEventScreenTouch.new()
		press.index = 3
		press.position = press_pos
		press.pressed = true
		get_viewport().push_input(press, true)
		for _i in 300:
			await get_tree().process_frame
		var release: InputEventScreenTouch = InputEventScreenTouch.new()
		release.index = 3
		release.position = press_pos
		release.pressed = false
		get_viewport().push_input(release, true)
		for _i in 8:
			await get_tree().process_frame
		shelf_x = _player.global_position.x
	else:
		shelf_x = -1.0
	_check(shelf_x <= 9.70 and shelf_x >= 9.20,
		"%s: the wooden display shelf blocks the learner (x=%.2f)" % [character, shelf_x])
	var stool_x: float = (await _walk(Vector3(7.8, 1.0, -53.1), "move_right", 700)).x
	_check(stool_x <= 8.45 and stool_x >= 8.00,
		"%s: the fixed stool blocks the learner (x=%.2f)" % [character, stool_x])
	var counter_z: float = (await _walk(Vector3(10.2, 1.0, -54.2), "move_down", 700)).z
	_check(counter_z <= -53.45 and counter_z >= -54.10,
		"%s: the serving counter blocks the learner (z=%.2f)" % [character, counter_z])

	# The approach from the marker must no longer meet that table.
	var anchor: Vector3 = _world.call("marker_anchor", "sari_sari_store") as Vector3
	_player.global_position = anchor
	for _i in 40:
		await get_tree().process_frame
	Input.action_press("move_right")
	for _i in 220:
		await get_tree().process_frame
	Input.action_release("move_right")
	for _i in 8:
		await get_tree().process_frame
	var approach_x: float = _player.global_position.x
	_check(approach_x >= 9.5,
		"%s: the marker-to-door approach is clear (x=%.2f)" % [character, approach_x])

	# The doorway itself stays passable.
	_player.global_position = Vector3(9.4, 1.0, -54.0)
	for _i in 30:
		await get_tree().process_frame
	Input.action_press("move_right")
	for _i in 160:
		await get_tree().process_frame
	Input.action_release("move_right")
	for _i in 8:
		await get_tree().process_frame
	var entry_x: float = _player.global_position.x
	_check(entry_x >= 10.5,
		"%s: the learner can enter through the doorway (x=%.2f)" % [character, entry_x])


func _walk(start: Vector3, action: String, frames: int) -> Vector3:
	_player.global_position = start
	for _i in 40:
		await get_tree().process_frame
	Input.action_press(action)
	for _i in frames:
		await get_tree().process_frame
	Input.action_release(action)
	for _i in 8:
		await get_tree().process_frame
	return _player.global_position


func _check_collider(
	body: StaticBody3D, name: String, centre: Vector3, size: Vector3, character: String
) -> void:
	var shape: CollisionShape3D = body.get_node_or_null(name) as CollisionShape3D
	var box: BoxShape3D = shape.shape as BoxShape3D if shape != null else null
	_check(shape != null and box != null, "%s: %s exists" % [character, name])
	if shape == null:
		return
	_check(not shape.disabled, "%s: %s is active" % [character, name])
	_check(box != null and box.size.is_equal_approx(size),
		"%s: %s size %s (want %s)" % [
			character, name, box.size if box != null else Vector3.ZERO, size])
	_check(shape.global_position.is_equal_approx(centre),
		"%s: %s at %s (want %s)" % [character, name, shape.global_position, centre])


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _finish() -> void:
	ActivityReviewMode.clear_test_override()
	if _world != null and is_instance_valid(_world):
		_world.free()
	if _save != null and not _save.finish():
		_failures += 1
	print("== store display: %d check(s), %d failure(s) ==" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
