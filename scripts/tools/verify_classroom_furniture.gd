extends SceneTree
## Verifies the production learner furniture against its DepEd-inspired reference
## dimensions and the classroom layout that places it.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_classroom_furniture.gd -- --test-save-dir=user://__test_saves__/<suite>/<run>
##
## Measures the real nodes of VillageWorld.tscn in each building's local space, so a
## wrong building yaw, a missing chair, an oversized collider or an overlapping row is
## caught as a failure rather than trusted from the generator's own names.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"
const ROOM_W: float = 7.0
const DESK_H: float = 0.67
const DESK_L: float = 0.60
const DESK_W: float = 0.40
const SEAT_H: float = 0.39
const SEAT_W: float = 0.37
const SEAT_D: float = 0.38
const BACK_H: float = 0.70
const BACK_W: float = 0.41
const CHAIR_OFFSET: float = 0.48
const TOL: float = 0.03
const CLASSROOMS: Array[String] = [
	"A_0_F0", "A_1_F0", "A_2_F0", "A_0_F1", "A_1_F1", "A_2_F1",
	"B_0_F0", "B_1_F0", "B_2_F0", "B_3_F0",
]

var _checks: int = 0
var _failures: int = 0
var _desks: int = 0
var _chairs: int = 0


func _initialize() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		print("FURNITURE: cannot load %s" % SCENE_PATH)
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	for _i: int in 12:
		await process_frame
	var campus: Node3D = world.get_node_or_null("SchoolCampus") as Node3D
	_check(campus != null, "SchoolCampus exists")
	if campus == null:
		_finish()
		return
	for building_name: String in ["A_Building", "B_Building"]:
		var building: Node3D = campus.get_node_or_null(building_name) as Node3D
		_check(building != null, "%s exists" % building_name)
		if building != null:
			_check_building(building)
	_check(_desks == 90, "90 learner desks in 10 classrooms (got %d)" % _desks)
	_check(_chairs == 90, "90 learner chairs, one per desk (got %d)" % _chairs)
	_check_c_special_rooms(campus)
	_finish()


## Phase 1 of Building C: reading chairs at both reading tables, lab stools at
## the science benches, and themed display boards in place of chalkboards.
func _check_c_special_rooms(campus: Node3D) -> void:
	var c: Node3D = campus.get_node_or_null("C_Building") as Node3D
	_check(c != null, "C_Building exists")
	if c == null:
		return
	for spec: Dictionary in [
		{"room": "C_0_F0", "chairs": 4, "stools": 0},
		{"room": "C_2_F0", "chairs": 0, "stools": 3},
		{"room": "C_3_F0", "chairs": 4, "stools": 0},
	]:
		var room: String = str(spec["room"])
		var chairs: int = 0
		var stools: int = 0
		var display: bool = false
		var old_board: bool = false
		for n in c.get_children():
			var nn: String = String(n.name)
			if nn.begins_with(room + "_ReadingChair_"):
				chairs += 1
			elif nn.begins_with(room + "_Stool_"):
				stools += 1
			elif nn.begins_with(room + "_DisplayBoard"):
				display = true
			elif nn == room + "_Board":
				old_board = true
		_check(chairs == int(spec["chairs"]), "%s has %d reading chairs (got %d)" % [room, spec["chairs"], chairs])
		_check(stools == int(spec["stools"]), "%s has %d lab stools (got %d)" % [room, spec["stools"], stools])
		_check(display and not old_board, "%s has a themed display board instead of a chalkboard" % room)


func _check_building(building: Node3D) -> void:
	var inv: Transform3D = building.global_transform.affine_inverse()
	var body: StaticBody3D = building.get_node_or_null(building.name.trim_suffix("_Building") + "Body") as StaticBody3D
	_check(body != null, "%s has its StaticBody3D" % building.name)
	for room: String in CLASSROOMS:
		if not room.begins_with(building.name.substr(0, 1) + "_"):
			continue
		var floor_node: Node3D = building.get_node_or_null(room + "_Floor") as Node3D
		_check(floor_node != null, "%s floor exists" % room)
		if floor_node == null:
			continue
		var floor_local: Vector3 = inv * floor_node.global_position
		var room_x: float = floor_local.x
		var floor_top: float = floor_local.y + 0.06
		var room_desks: int = 0
		var room_chairs: int = 0
		var envelopes: Array[AABB] = []
		for child in building.get_children():
			if not (child is Node3D) or not String(child.name).begins_with(room + "_Desk_"):
				continue
			var desk: Node3D = child as Node3D
			var suffix: String = String(desk.name).substr(String(desk.name).rfind("_Desk_") + 6)
			var chair: Node3D = building.get_node_or_null("%s_Chair_%s" % [room, suffix]) as Node3D
			room_desks += 1
			_check(chair != null, "%s has a chair" % desk.name)
			var desk_local: Vector3 = inv * desk.global_position
			var box: AABB = _measure(desk, "Top", inv)
			_check(_near(box.size.x, DESK_L) and _near(box.size.z, DESK_W),
				"%s top is %.2f x %.2f m (got %.2f x %.2f)" % [desk.name, DESK_L, DESK_W, box.size.x, box.size.z])
			_check(_near(box.end.y, floor_top + DESK_H, 0.02),
				"%s top is %.2f m high (got %.2f)" % [desk.name, DESK_H, box.end.y - floor_top])
			envelopes.append(_envelope(desk_local, 0.30, 0.20))
			if body != null:
				_check(body.get_node_or_null(desk.name + "_Collision") != null,
					"%s has a collider" % desk.name)
			_check(_is_blocked(building, desk_local, floor_top), "%s blocks the player" % desk.name)
			if chair == null:
				continue
			room_chairs += 1
			var chair_local: Vector3 = inv * chair.global_position
			_check(absf(chair_local.z - desk_local.z - CHAIR_OFFSET) < TOL,
				"%s chair sits behind its desk (offset %.2f, got %.2f)" % [
					desk.name, CHAIR_OFFSET, chair_local.z - desk_local.z])
			var seat: AABB = _measure(chair, "Seat", inv)
			_check(_near(seat.size.x, SEAT_W) and _near(seat.size.z, SEAT_D),
				"%s seat is %.2f x %.2f m (got %.2f x %.2f)" % [chair.name, SEAT_W, SEAT_D, seat.size.x, seat.size.z])
			_check(_near(seat.end.y, floor_top + SEAT_H, 0.02),
				"%s seat is %.2f m high (got %.2f)" % [chair.name, SEAT_H, seat.end.y - floor_top])
			var back: AABB = _measure(chair, "Backrest", inv)
			_check(_near(back.size.x, BACK_W, 0.05) and back.end.y - floor_top <= BACK_H + TOL,
				"%s backrest top <= %.2f m (got %.2f)" % [chair.name, BACK_H, back.end.y - floor_top])
			# The approved seat/backrest are rounded slabs. They must be indexed with
			# UVs and tangents or the static batcher silently drops their triangles.
			var seat_mesh: MeshInstance3D = null
			for c in chair.get_children():
				if c is MeshInstance3D and String(c.name).ends_with("_Seat"):
					seat_mesh = c as MeshInstance3D
			if seat_mesh != null and seat_mesh.mesh is ArrayMesh:
				var arrays: Array = (seat_mesh.mesh as ArrayMesh).surface_get_arrays(0)
				_check(arrays[Mesh.ARRAY_INDEX] != null
					and (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0,
					"%s seat is indexed for batching" % chair.name)
				_check(arrays[Mesh.ARRAY_TEX_UV] != null and arrays[Mesh.ARRAY_TANGENT] != null,
					"%s seat has UVs and tangents" % chair.name)
			envelopes.append(_envelope(chair_local + Vector3(0.0, 0.0, 0.03), 0.205, 0.22))
			if body != null:
				_check(body.get_node_or_null(chair.name + "_SeatCollision") != null
					and body.get_node_or_null(chair.name + "_BackCollision") != null,
					"%s has seat and back colliders" % chair.name)
			_check(_is_blocked(building, chair_local, floor_top), "%s blocks the player" % chair.name)
		_check(room_desks == 9 and room_chairs == 9,
			"%s has 9 desk/chair sets (got %d/%d)" % [room, room_desks, room_chairs])
		_desks += room_desks
		_chairs += room_chairs
		# Room bounds: keep the outer 0.6 m of the 7 m width and the wall lines clear.
		var inside: bool = true
		for box: AABB in envelopes:
			if box.position.x < room_x - ROOM_W * 0.5 + 0.3 or box.end.x > room_x + ROOM_W * 0.5 - 0.3:
				inside = false
			if box.position.z < -5.8 or box.end.z > 1.9:
				inside = false
		_check(inside, "%s furniture stays clear of the walls" % room)
		# No two furniture envelopes may overlap in plan.
		var overlaps: int = 0
		for i: int in envelopes.size():
			for j: int in range(i + 1, envelopes.size()):
				if envelopes[i].intersects(envelopes[j]):
					overlaps += 1
		_check(overlaps == 0, "%s furniture does not overlap itself (%d overlaps)" % [room, overlaps])
		# Teacher's station present and clear of the first learner row.
		var teacher: Node3D = building.get_node_or_null(room + "_TeacherDesk") as Node3D
		var teacher_chair: Node3D = building.get_node_or_null(room + "_TeacherChair") as Node3D
		_check(teacher != null and teacher_chair != null, "%s has a teacher desk and chair" % room)
		if teacher != null:
			var teacher_local: Vector3 = inv * teacher.global_position
			var teacher_box: AABB = _measure(teacher, "Top", inv)
			_check(_near(teacher_box.size.x, 1.20) and _near(teacher_box.size.z, 0.60),
				"%s teacher top is 1.20 x 0.60 m (got %.2f x %.2f)" % [room, teacher_box.size.x, teacher_box.size.z])
			_check(_near(teacher_box.end.y, floor_top + 0.75, 0.02),
				"%s teacher top is 0.75 m high (got %.2f)" % [room, teacher_box.end.y - floor_top])
			_check(teacher_local.z < -4.0, "%s teacher desk is in the teaching area (z %.2f)" % [room, teacher_local.z])
		_check_aisles(building, room, room_x, floor_top)
		_check_blackboard(building, inv, room, room_x, floor_top, body)


## Measures the framed chalkboard: reference size, centring, mounting height, wall
## contact, complete frame, ledge accessories and the absence of player collision.
func _check_blackboard(building: Node3D, inv: Transform3D, room: String, room_x: float, floor_top: float, body: StaticBody3D) -> void:
	var board: Node3D = building.get_node_or_null(room + "_Board") as Node3D
	_check(board != null, "%s has a blackboard" % room)
	if board == null:
		return
	var roots: int = 0
	for c in building.get_children():
		if String(c.name).begins_with(room + "_Board"):
			roots += 1
	_check(roots == 1, "%s has exactly one blackboard (%d)" % [room, roots])
	var surface: MeshInstance3D = board.get_node_or_null("Surface") as MeshInstance3D
	_check(surface != null, "%s board has a writing surface" % room)
	if surface != null:
		var box: AABB = inv * (surface.global_transform * surface.get_aabb())
		_check(_near(box.size.x, 4.88) and _near(box.size.y, 1.22),
			"%s board is 4.88 x 1.22 m (got %.2f x %.2f)" % [room, box.size.x, box.size.y])
		_check(_near(box.get_center().x, room_x, 0.02),
			"%s board is centred on the teaching wall (x %.2f vs %.2f)" % [room, box.get_center().x, room_x])
		_check(_near(box.position.y, floor_top + 1.00, 0.02),
			"%s board bottom edge is 1.00 m above the floor (got %.2f)" % [room, box.position.y - floor_top])
		_check(box.end.y <= floor_top + 2.30,
			"%s board top is below 2.30 m (got %.2f)" % [room, box.end.y - floor_top])
	var board_local: Vector3 = inv * board.global_position
	_check(_near(board_local.z, -5.875, 0.01),
		"%s board is flush against the wall (z %.3f)" % [room, board_local.z])
	for part: String in ["FrameTop", "FrameBottom", "FrameLeft", "FrameRight"]:
		_check(board.get_node_or_null(part) != null, "%s board has %s" % [room, part])
	var ledge: MeshInstance3D = board.get_node_or_null("Ledge") as MeshInstance3D
	_check(ledge != null, "%s board has a chalk ledge" % room)
	var chalk_count: int = 0
	for i: int in 3:
		if board.get_node_or_null("Chalk_%d" % i) != null:
			chalk_count += 1
	_check(chalk_count >= 2, "%s board has 2+ chalk pieces (%d)" % [room, chalk_count])
	_check(board.get_node_or_null("EraserBody") != null and board.get_node_or_null("EraserFelt") != null,
		"%s board has an eraser" % room)
	if ledge != null:
		var ledge_box: AABB = inv * (ledge.global_transform * ledge.get_aabb())
		var chalk: MeshInstance3D = board.get_node_or_null("Chalk_0") as MeshInstance3D
		if chalk != null:
			var chalk_box: AABB = inv * (chalk.global_transform * chalk.get_aabb())
			_check(absf(chalk_box.position.y - ledge_box.end.y) <= 0.01,
				"%s chalk rests on the ledge (gap %.3f)" % [room, chalk_box.position.y - ledge_box.end.y])
	if body != null:
		var board_colliders: int = 0
		for shape in body.get_children():
			if String(shape.name).begins_with(room + "_Board"):
				board_colliders += 1
		_check(board_colliders == 0, "%s board adds no player collision (%d)" % [room, board_colliders])


## True when the player capsule overlaps a collider at a building-local point.
func _is_blocked(building: Node3D, local_point: Vector3, floor_top: float) -> bool:
	var space: PhysicsDirectSpaceState3D = building.get_world_3d().direct_space_state
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	params.shape = capsule
	params.transform = Transform3D(Basis(),
		building.global_transform * Vector3(local_point.x, floor_top + 0.87, local_point.z))
	params.collide_with_bodies = true
	params.collide_with_areas = false
	return not space.intersect_shape(params, 1).is_empty()


## Sweeps the real player capsule through the walking aisles and door approaches.
## Desks and chairs must block the learner, but never the routes between them.
func _check_aisles(building: Node3D, room: String, room_x: float, floor_top: float) -> void:
	var space: PhysicsDirectSpaceState3D = building.get_world_3d().direct_space_state
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var points: Array[Vector3] = []
	for row: int in 3:
		var dz: float = -3.20 + float(row) * 1.70
		points.append(Vector3(room_x - 0.90, 0.0, dz))
		points.append(Vector3(room_x + 0.90, 0.0, dz))
	for row: int in 2:
		var dz: float = -3.20 + float(row) * 1.70 + 1.09
		for col: int in 3:
			points.append(Vector3(room_x - 1.80 + float(col) * 1.80, 0.0, dz))
	for dx: float in [-1.75, 0.0, 1.75]:
		points.append(Vector3(room_x + dx, 0.0, 1.30))
	var clear: int = 0
	var blocked: Array[String] = []
	for point: Vector3 in points:
		var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		params.shape = capsule
		var world_point: Vector3 = building.global_transform * Vector3(point.x, floor_top + 0.87, point.z)
		params.transform = Transform3D(Basis(), world_point)
		params.collide_with_bodies = true
		params.collide_with_areas = false
		if space.intersect_shape(params, 1).is_empty():
			clear += 1
		else:
			var hit: Dictionary = space.intersect_shape(params, 1)[0]
			var co: CollisionObject3D = hit.get("collider") as CollisionObject3D
			var where: String = "?"
			if co != null:
				var owner_id: int = co.shape_find_owner(int(hit.get("shape", 0)))
				var owner_node: Object = co.shape_owner_get_owner(owner_id)
				where = "%s/%s" % [co.name, owner_node.name if owner_node is Node else "?"]
			blocked.append("(%.2f, %.2f)=%s" % [point.x, point.z, where])
	_check(clear == points.size(),
		"%s aisles and door approaches admit the player capsule (%d/%d clear) blocked %s" % [
			room, clear, points.size(), ", ".join(blocked)])


func _measure(node: Node3D, part: String, inv: Transform3D) -> AABB:
	for n in node.get_children():
		if n is MeshInstance3D and String(n.name).ends_with("_" + part):
			var mi: MeshInstance3D = n as MeshInstance3D
			# Measure in building-local space: B is yawed -90 degrees, which would
			# otherwise swap the desk's length and width in a world-space AABB.
			return inv * (mi.global_transform * mi.get_aabb())
		if n is Node3D and String(n.name).ends_with("_Back"):
			for c in n.get_children():
				if c is MeshInstance3D and String(c.name).ends_with("_" + part):
					var mi2: MeshInstance3D = c as MeshInstance3D
					return inv * (mi2.global_transform * mi2.get_aabb())
	return AABB()


func _envelope(centre: Vector3, half_x: float, half_z: float) -> AABB:
	return AABB(Vector3(centre.x - half_x, 0.0, centre.z - half_z),
		Vector3(half_x * 2.0, 0.75, half_z * 2.0))


func _near(value: float, expected: float, tolerance: float = TOL) -> bool:
	return absf(value - expected) <= tolerance


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
	else:
		_failures += 1
		print("  FAIL  %s" % message)


func _finish() -> void:
	print("")
	print("FURNITURE RESULT: %s (%d checks, %d failed)" % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures,
	])
	quit(0 if _failures == 0 else 1)
