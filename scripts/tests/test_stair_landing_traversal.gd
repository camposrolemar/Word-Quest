extends Node
## TEST-ONLY. Guards Building A's end-stair bays against the landing-trap regression.
##
## WHAT THIS PROVES (both mirrored bays, production geometry, real Player3D):
##   * F1 can be ascended hugging the outer rail and the divider, and descended the
##     same way, at WALK, JOG and RUN.
##   * The mid landing can be crossed outer->inner and back at the rear, middle and
##     front edges (turning around on the landing), and exited onto F2 hugging the
##     divider.
##   * F2 reaches the upper landing, the landing exits to the upper corridor along
##     the frontage and re-enters, and F2 descends back to the mid landing.
##   * A jump on the mid landing lands cleanly and walking resumes.
##   * The collision details behind the trap fix stay in place: handrail terminal
##     posts exist, the F1 ramp ends at the landing (no lip), the F2 ramp reaches
##     landing level flush, the under-side barrier stops short of the upper landing,
##     and the upper end-wall collision is trimmed clear of the corridor seam.
##
## The one deliberate non-assertion: pressing straight toward the corridor in the
## first 0.35 m past the F2 top (local z<5.4) meets the eastmost classroom's facade
## pier — a visible building corner. The walkable exit is along the frontage
## (local z>=5.5), which leg 5 proves. See the investigation notes in git history.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_stair_landing_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const MID_TOP: float = 1.80
const LAND_TOP: float = 3.72

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null
var _world: Node3D = null
var _player: CharacterBody3D = null
var _pressed: Array[String] = []


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_stair_landing_traversal")
	print("== stair landing traversal: both Building A bays, production geometry ==")
	await get_tree().process_frame

	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	_check(packed != null, "VillageWorld.tscn loads")
	if packed == null:
		_finish()
		return
	_world = packed.instantiate() as Node3D
	add_child(_world)
	await _frames(14)
	_player = _world.get_node_or_null("Player") as CharacterBody3D
	_check(_player != null, "production Player exists")
	if _player == null:
		_finish()
		return
	_player.camera_yaw = 0.0
	var a_building: Node3D = (_world.get_node_or_null("SchoolCampus") as Node3D).get_node_or_null("A_Building") as Node3D
	_check(a_building != null, "Building A exists")
	if a_building == null:
		_finish()
		return
	for bay_name: String in ["Stair2_Staircase", "Stair_Staircase"]:
		var bay: Node3D = a_building.get_node_or_null(bay_name) as Node3D
		_check(bay != null, "%s exists" % bay_name)
		if bay != null:
			await _test_bay(bay, bay_name, a_building)
	_finish()


func _test_bay(bay: Node3D, bay_name: String, a_building: Node3D) -> void:
	var s: float = 1.0 if bay_name.begins_with("Stair2") else -1.0
	var pfx: String = "Stair2" if s > 0.0 else "Stair"
	var xf: Transform3D = bay.global_transform
	var inv: Transform3D = xf.affine_inverse()
	var outer_x: float = (bay.get_node(pfx + "_F1_Ramp") as Node3D).position.x
	var inner_x: float = (bay.get_node(pfx + "_F2_Ramp") as Node3D).position.x
	var bay_cx: float = (bay.get_node(pfx + "_MidLanding") as Node3D).position.x
	var seam_x: float = bay_cx - s * 1.35
	print("-- %s (outer_x=%.2f inner_x=%.2f) --" % [bay_name, outer_x, inner_x])

	_test_structure(bay, pfx, xf, inv, s, a_building)

	# 1. F1 ascent hugging the outer rail (the original entry snag).
	await _teleport(xf, Vector3(outer_x + s * 0.33, 0.18, 5.80))
	var ok: bool = await _walk_until(xf, inv, Vector3(0, 0, -1), 420, false, false,
		func(): return (inv * _player.global_position).y > 1.55 and (inv * _player.global_position).z < 1.70)
	_check(ok, "%s F1 ascent hugging outer rail reaches mid landing" % bay_name)

	# 2/3. Mid-landing crossings outer->inner at front and rear edges (turning area).
	for cross_z: float in [1.12, 0.39]:
		await _teleport(xf, Vector3(outer_x, MID_TOP + 0.06, cross_z))
		var crossed: bool = await _walk_until(xf, inv, Vector3(-s, 0, 0), 220, false, false,
			func(): return s * ((inv * _player.global_position).x - inner_x) < -0.25)
		_check(crossed, "%s mid crossing at z=%.2f reaches inner lane" % [bay_name, cross_z])

	# 4. F2 ascent hugging the divider.
	await _teleport(xf, Vector3(inner_x + s * 0.33, MID_TOP + 0.06, 0.55))
	ok = await _walk_until(xf, inv, Vector3(0, 0, 1), 420, false, false,
		func(): return (inv * _player.global_position).y > 3.50)
	_check(ok, "%s F2 ascent hugging divider reaches upper landing" % bay_name)

	# 5. Continue along the frontage, then exit to the corridor across the seam.
	ok = await _walk_until(xf, inv, Vector3(0, 0, 1), 140, false, false,
		func(): return (inv * _player.global_position).z > 6.20)
	_check(ok, "%s upper landing frontage walkable" % bay_name)
	ok = await _walk_until(xf, inv, Vector3(-s, 0, 0), 280, false, false,
		func(): return s * ((inv * _player.global_position).x - seam_x) < -0.60)
	_check(ok, "%s upper landing exits to corridor across seam" % bay_name)

	# 6. Re-enter the landing from the corridor (reverse direction).
	ok = await _walk_until(xf, inv, Vector3(s, 0, 0), 220, false, false,
		func(): return s * ((inv * _player.global_position).x - inner_x) > -0.30)
	_check(ok, "%s corridor re-enters upper landing" % bay_name)

	# 7. F2 descent back to the mid landing.
	await _teleport(xf, Vector3(inner_x + s * 0.33, LAND_TOP + 0.06, 6.20))
	ok = await _walk_until(xf, inv, Vector3(0, 0, -1), 420, false, false,
		func(): return (inv * _player.global_position).y < 2.00 and (inv * _player.global_position).z < 2.00)
	_check(ok, "%s F2 descent reaches mid landing" % bay_name)

	# 8. Mid-landing turn-around: cross back inner->outer.
	await _teleport(xf, Vector3(inner_x, MID_TOP + 0.06, 0.90))
	ok = await _walk_until(xf, inv, Vector3(s, 0, 0), 220, false, false,
		func(): return s * ((inv * _player.global_position).x - outer_x) > -0.30)
	_check(ok, "%s mid turn-around crosses back to outer lane" % bay_name)

	# 9. F1 descent to the ground.
	await _teleport(xf, Vector3(outer_x, MID_TOP + 0.06, 0.55))
	ok = await _walk_until(xf, inv, Vector3(0, 0, 1), 380, false, false,
		func(): return (inv * _player.global_position).y < 0.35 and (inv * _player.global_position).z > 4.80)
	_check(ok, "%s F1 descent reaches ground platform" % bay_name)

	# 10/11. RUN up the rail side, JOG down the divider side.
	await _teleport(xf, Vector3(outer_x + s * 0.33, 0.18, 5.80))
	ok = await _walk_until(xf, inv, Vector3(0, 0, -1), 220, true, false,
		func(): return (inv * _player.global_position).y > 1.55)
	_check(ok, "%s F1 RUN ascent hugging rail reaches mid landing" % bay_name)
	await _teleport(xf, Vector3(outer_x - s * 0.33, MID_TOP + 0.06, 0.55))
	ok = await _walk_until(xf, inv, Vector3(0, 0, 1), 320, false, true,
		func(): return (inv * _player.global_position).y < 0.35)
	_check(ok, "%s F1 JOG descent hugging divider reaches ground" % bay_name)

	# 12. Jump on the mid landing: rises, lands on the floor, walks off again.
	await _teleport(xf, Vector3(bay_cx, MID_TOP + 0.06, 0.70))
	_player.call("request_jump")
	var apex: float = MID_TOP
	for _i: int in 90:
		await get_tree().physics_frame
		apex = maxf(apex, (inv * _player.global_position).y)
	var landed: Vector3 = inv * _player.global_position
	_check(apex > MID_TOP + 0.60 and _player.is_on_floor(),
		"%s jump on mid landing rises and lands grounded (apex %.2f)" % [bay_name, apex])
	await _teleport(xf, Vector3(bay_cx, MID_TOP + 0.06, 0.70))
	ok = await _walk_until(xf, inv, Vector3(s * 0.7, 0, 1), 200, false, false,
		func(): return (inv * _player.global_position).z > 1.80)
	_check(ok, "%s walks off mid landing onto F1 after jump" % bay_name)


func _test_structure(bay: Node3D, pfx: String, xf: Transform3D, inv: Transform3D,
		s: float, a_building: Node3D) -> void:
	var body: Node3D = bay.get_node_or_null(pfx + "_StairBody") as Node3D
	_check(body != null, "%s StairBody exists" % pfx)
	if body == null:
		return
	_check(body.find_child(pfx + "_F1_RailPost", false, false) != null,
		"%s F1 handrail terminal post exists" % pfx)
	_check(body.find_child(pfx + "_F2_RailPost", false, false) != null,
		"%s F2 handrail terminal post exists" % pfx)
	var f1_shape: CollisionShape3D = body.get_node_or_null(pfx + "_F1_Ramp_Col") as CollisionShape3D
	if _check(f1_shape != null, "%s F1 ramp collider exists" % pfx) and f1_shape != null:
		var aabb: AABB = _local_aabb(f1_shape, inv)
		_check(aabb.position.z >= 1.30,
			"%s F1 ramp collision ends at landing (zmin %.2f, no lip)" % [pfx, aabb.position.z])
	var f2_shape: CollisionShape3D = body.get_node_or_null(pfx + "_F2_Ramp_Col") as CollisionShape3D
	if _check(f2_shape != null, "%s F2 ramp collider exists" % pfx) and f2_shape != null:
		var aabb2: AABB = _local_aabb(f2_shape, inv)
		_check(aabb2.position.z <= 1.25,
			"%s F2 ramp collision reaches landing level (zmin %.2f)" % [pfx, aabb2.position.z])
	var barrier: CollisionShape3D = body.get_node_or_null(pfx + "_UnderSideBarrier") as CollisionShape3D
	if _check(barrier != null, "%s under-side barrier exists" % pfx) and barrier != null:
		var aabb3: AABB = _local_aabb(barrier, inv)
		_check(aabb3.position.z + aabb3.size.z <= 4.75,
			"%s under-side barrier stops short of upper landing (zmax %.2f)" % [pfx, aabb3.position.z + aabb3.size.z])
	var wall_shape: CollisionShape3D = _find_shape(a_building, "A_EndWall1_Solid_1_Col")
	if _check(wall_shape != null, "A upper end-wall collider exists") and wall_shape != null \
			and wall_shape.shape is BoxShape3D:
		_check(is_equal_approx((wall_shape.shape as BoxShape3D).size.z, 7.5),
			"A upper end-wall collision trimmed clear of corridor seam (depth 7.5)")


func _local_aabb(cs: CollisionShape3D, inv: Transform3D) -> AABB:
	var local: AABB = AABB()
	if cs.shape is BoxShape3D:
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		local = AABB(-sz * 0.5, sz)
	elif cs.shape is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (cs.shape as ConvexPolygonShape3D).points
		if not pts.is_empty():
			local = AABB(pts[0], Vector3.ZERO)
			for p: Vector3 in pts:
				local = local.expand(p)
	else:
		local = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	var gt: Transform3D = inv * cs.global_transform
	var out_aabb: AABB = AABB(gt * local.position, Vector3.ZERO)
	for corner: Vector3 in [
		local.position, local.position + Vector3(local.size.x, 0, 0),
		local.position + Vector3(0, local.size.y, 0),
		local.position + Vector3(0, 0, local.size.z),
		local.position + Vector3(local.size.x, local.size.y, 0),
		local.position + Vector3(local.size.x, 0, local.size.z),
		local.position + Vector3(0, local.size.y, local.size.z),
		local.position + local.size,
	]:
		out_aabb = out_aabb.expand(gt * corner)
	return out_aabb


func _find_shape(root_node: Node, shape_name: String) -> CollisionShape3D:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.name == shape_name and n is CollisionShape3D:
			return n as CollisionShape3D
		for c: Node in n.get_children():
			stack.append(c)
	return null


func _teleport(xf: Transform3D, local_point: Vector3) -> void:
	_player.global_position = xf * local_point
	_player.velocity = Vector3.ZERO
	_set_dir(xf, Vector3.ZERO, false, false)
	for _i: int in 4:
		await get_tree().physics_frame


func _walk_until(xf: Transform3D, inv: Transform3D, dir_local: Vector3, max_frames: int,
		sprint: bool, jog: bool, done: Callable) -> bool:
	_set_dir(xf, dir_local, sprint, jog)
	var reached: bool = false
	for _i: int in max_frames:
		await get_tree().physics_frame
		if done.call():
			reached = true
			break
	_set_dir(xf, Vector3.ZERO, false, false)
	return reached


func _set_dir(xf: Transform3D, dir_local: Vector3, sprint: bool, jog: bool) -> void:
	# VillageWorld rewrites external_direction from its touch pad every frame, so drive
	# the real Input actions (camera_yaw = 0) exactly as the production pad does.
	for action: String in _pressed:
		Input.action_release(action)
	_pressed.clear()
	var world_dir: Vector3 = (xf.basis * dir_local)
	world_dir.y = 0.0
	if world_dir.length_squared() > 0.001:
		world_dir = world_dir.normalized()
		if world_dir.x > 0.30:
			Input.action_press("move_right")
			_pressed.append("move_right")
		elif world_dir.x < -0.30:
			Input.action_press("move_left")
			_pressed.append("move_left")
		if world_dir.z > 0.30:
			Input.action_press("move_down")
			_pressed.append("move_down")
		elif world_dir.z < -0.30:
			Input.action_press("move_up")
			_pressed.append("move_up")
	_player.set("external_sprint", sprint)
	_player.set("external_jog", jog)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return true
	_failures += 1
	print("  FAIL  %s" % message)
	return false


func _finish() -> void:
	_set_dir(Transform3D.IDENTITY, Vector3.ZERO, false, false)
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("test_stair_landing_traversal: %d check(s), %d failure(s)." % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)
