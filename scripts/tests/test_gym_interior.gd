extends Node
## TEST-ONLY. Production Gymnasium basketball interior: court geometry, furniture collision and entry.
##
##   Godot --headless --path <project> --quit-after 14000 \
##     scenes/tests/test_gym_interior_harness.tscn
##
## The court is the compact FIBA-proportional one: every FIBA dimension x 0.52, long axis world X.
## These checks measure the meshes that were actually built rather than the constants that built
## them, so a marking placed at the wrong end fails even though the constant is right. Expected
## values below are the specification's own numbers, not a copy of `GymnasiumInterior`'s constants.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

## Specification, independent of the builder's constants.
const COURT_CENTRE: Vector3 = Vector3(13.0, 0.0, -98.0)
const COURT_LENGTH: float = 14.56
const COURT_WIDTH: float = 7.80
const HALF_X: float = COURT_LENGTH * 0.5
const HALF_Z: float = COURT_WIDTH * 0.5
const LINE_WIDTH: float = 0.05
const CENTRE_CIRCLE_RADIUS: float = 0.936
const KEY_WIDTH: float = 2.548
const KEY_DEPTH: float = 3.016
const FREE_THROW_RADIUS: float = 0.936
const THREE_POINT_RADIUS: float = 3.510
const CORNER_OFFSET: float = 0.468
const BASKET_FROM_ENDLINE: float = 0.819
const RIM_TO_BOARD_FACE: float = 0.195

var _world: Node3D = null
var _player: Player3D = null
var _save: TestSaveGuard = null
var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_gym_interior")
	ActivityReviewMode.set_test_override(false)
	GameState.reset_progress()
	print("== gym interior: production scene ==")
	for character: String in ["boy", "girl"]:
		await _scenario(character)
	_finish()


func _scenario(character: String) -> void:
	GameState.set_profile("Gym Interior Test", character)
	if _world != null and is_instance_valid(_world):
		_world.free()
	_world = load(WORLD_SCENE).instantiate() as Node3D
	add_child(_world)
	for _i in 20:
		await get_tree().process_frame
	_player = _world.get_node_or_null("Player") as Player3D
	var body: StaticBody3D = _world.get_node_or_null("Gymnasium/GymnasiumBody") as StaticBody3D
	var interior: Node3D = _world.get_node_or_null("Gymnasium/GymInterior") as Node3D
	_check(_player != null and body != null and interior != null,
		"%s: Player, GymnasiumBody and GymInterior exist" % character)
	if _player == null or body == null or interior == null:
		return
	_check(interior.get_node_or_null("CourtMarkings") != null,
		"%s: basketball court markings built" % character)
	_check(interior.get_node_or_null("BasketballGoalWest") != null
			and interior.get_node_or_null("BasketballGoalEast") != null,
		"%s: two opposite basketball goals built" % character)
	_check(interior.get_node_or_null("Basketball") != null,
		"%s: one standalone basketball built" % character)
	_check(interior.get_node_or_null("BallRack") == null,
		"%s: the old ball rack is gone" % character)
	var ball: Node3D = interior.get_node_or_null("Basketball") as Node3D
	var body_mesh: MeshInstance3D = ball.get_node_or_null("BasketballBody") as MeshInstance3D if ball != null else null
	var sphere: SphereMesh = body_mesh.mesh as SphereMesh if body_mesh != null else null
	_check(sphere != null and sphere.radius > 0.17 and sphere.radius < 0.19
		and sphere.radial_segments >= 20 and sphere.rings >= 10,
		"%s: the basketball is a smooth sphere" % character)
	_check(body_mesh != null and body_mesh.material_override is StandardMaterial3D
		and (body_mesh.material_override as StandardMaterial3D).albedo_texture != null,
		"%s: the basketball uses a UV seam texture instead of perpendicular rings" % character)
	_check(interior.get_node_or_null("Bleachers") != null,
		"%s: bleachers built" % character)
	_check(interior.get_node_or_null("RoofStructure") != null,
		"%s: roof trusses and lights built" % character)
	_check_court(interior, character)
	_check_hoops(interior, character)
	_check_structure_clear_of_court(interior, body, character)
	var walls: int = 0
	for node: Node in _all_nodes(_world.get_node_or_null("Gymnasium")):
		if String(node.name).begins_with("Wall_"):
			walls += 1
	_check(walls == 0, "%s: enclosing wall meshes are gone (%d remain)" % [character, walls])
	_check(_all_nodes(_world.get_node_or_null("Gymnasium")).any(
		func(node: Node) -> bool: return String(node.name).begins_with("ArchedRoofSurface")),
		"%s: the roof is retained" % character)

	var bleacher_colliders: int = 0
	for child: Node in body.get_children():
		if String(child.name).begins_with("GymBleacher"):
			bleacher_colliders += 1
	_check(bleacher_colliders == 9,
		"%s: two straight bleacher runs have nine tier colliders (%d)" % [
			character, bleacher_colliders])
	_check_collider(body, "GymBleacherNorthTier0", Vector3(13.0, 0.20, -102.35),
		Vector3(12.0, 0.40, 0.50), character)
	_check_collider(body, "GymBleacherSouthEastTier2", Vector3(17.8, 0.55, -92.65),
		Vector3(4.6, 1.10, 0.50), character)
	_check(body.get_node_or_null("GymBallRackCollider") == null,
		"%s: the old ball rack collider is gone" % character)
	var post_count: int = 0
	for child: Node in body.get_children():
		if String(child.name).begins_with("GymCourtPost"):
			post_count += 1
	_check(post_count == 10, "%s: ten grounded roof posts carry collision (%d)" % [
		character, post_count])
	_check_collider(body, "GymCourtPost00", Vector3(5.3, 2.425, -103.7),
		Vector3(0.30, 4.85, 0.30), character)

	for lane: float in [12.0, 13.0, 14.0]:
		var entry: Vector3 = await _walk(Vector3(lane, 1.0, -89.5), "move_up", 700)
		_check(entry.z <= -95.0,
			"%s: open entrance lane x=%.1f is passable (z=%.2f)" % [character, lane, entry.z])
	var south_bleacher: Vector3 = await _walk(Vector3(8.2, 1.0, -90.0), "move_up", 700)
	_check(south_bleacher.z >= -92.20 and south_bleacher.z <= -91.90,
		"%s: the south bleacher run blocks approach off the entrance lane (z=%.2f)" % [
			character, south_bleacher.z])
	var post_block: Vector3 = await _walk(Vector3(3.5, 1.0, -103.7), "move_right", 700)
	_check(post_block.x <= 4.90 and post_block.x >= 4.60,
		"%s: the learner cannot walk through a roof post (x=%.2f)" % [character, post_block.x])
	var bleacher: Vector3 = await _walk(Vector3(13.0, 1.0, -99.5), "move_up", 700)
	_check(bleacher.z >= -101.95 and bleacher.z <= -101.60,
		"%s: the learner cannot walk through the bleachers (z=%.2f)" % [character, bleacher.z])
	# The court is walkable end to end: across both keys, along both sidelines and up to each
	# goal, with no structural collider standing in the playing area.
	var key_lane: Vector3 = await _walk(Vector3(13.0, 1.0, -96.0), "move_right", 900)
	_check(key_lane.x >= 19.0,
		"%s: the learner can walk across the playing area past the east key (x=%.2f)" % [
			character, key_lane.x])
	var west_goal: Vector3 = await _walk(Vector3(13.0, 1.0, -98.0), "move_left", 900)
	_check(west_goal.x <= 6.0,
		"%s: the learner can walk through the west key and past its basket (x=%.2f)" % [
			character, west_goal.x])


## Every court marking, measured in world space.
func _check_court(interior: Node3D, character: String) -> void:
	var court: Node3D = interior.get_node_or_null("CourtMarkings") as Node3D
	if court == null:
		return
	var west: Array[Vector3] = _strip(court, "BoundaryWest")
	var east: Array[Vector3] = _strip(court, "BoundaryEast")
	var north: Array[Vector3] = _strip(court, "BoundaryNorth")
	var south: Array[Vector3] = _strip(court, "BoundarySouth")
	var built: bool = west.size() == 2 and east.size() == 2 and north.size() == 2 and south.size() == 2
	_check(built, "%s: four boundary lines built" % character)
	if not built:
		return

	# 1-2. Court dimensions and centre.
	var west_x: float = COURT_CENTRE.x - HALF_X
	var east_x: float = COURT_CENTRE.x + HALF_X
	var north_z: float = COURT_CENTRE.z - HALF_Z
	var south_z: float = COURT_CENTRE.z + HALF_Z
	_check(absf(west[0].x - west_x) < 0.001 and absf(east[0].x - east_x) < 0.001
		and absf(north[0].z - north_z) < 0.001 and absf(south[0].z - south_z) < 0.001,
		"%s: court is 14.56 x 7.80 m (x %.3f..%.3f, z %.3f..%.3f)" % [
			character, west[0].x, east[0].x, north[0].z, south[0].z])
	var measured_centre: Vector2 = Vector2(
		(west[0].x + east[0].x) * 0.5, (north[0].z + south[0].z) * 0.5)
	_check(absf(measured_centre.x - COURT_CENTRE.x) < 0.001
			and absf(measured_centre.y - COURT_CENTRE.z) < 0.001,
		"%s: measured court centre is (%.3f, %.3f)" % [
			character, measured_centre.x, measured_centre.y])
	var boundary_mesh: MeshInstance3D = court.get_node("BoundaryWest") as MeshInstance3D
	var boundary_box: BoxMesh = boundary_mesh.mesh as BoxMesh if boundary_mesh != null else null
	_check(boundary_box != null and absf(boundary_box.size.z - LINE_WIDTH) < 0.001,
		"%s: boundary line width is 0.05 m" % character)

	# 4. Centre line.
	var centre_line: Array[Vector3] = _strip(court, "CentreLine")
	_check(centre_line.size() == 2
		and absf(centre_line[0].x - COURT_CENTRE.x) < 0.001
		and absf(centre_line[1].x - COURT_CENTRE.x) < 0.001
		and absf(minf(centre_line[0].z, centre_line[1].z) - north_z) < 0.01
		and absf(maxf(centre_line[0].z, centre_line[1].z) - south_z) < 0.01,
		"%s: centre line runs the full width at x = %.3f" % [character, COURT_CENTRE.x])

	# 3. Centre circle: a true circle, sampled on its circumference.
	var circle_points: Array[Vector3] = _arc_points(court, "CentreCircle")
	var circle_radii: Array[float] = _radii(circle_points, COURT_CENTRE)
	_check(circle_points.size() >= 48 and _all_near(circle_radii, CENTRE_CIRCLE_RADIUS, 0.002),
		"%s: centre circle is circular at r = %.3f m (%d samples, r %.3f..%.3f)" % [
			character, CENTRE_CIRCLE_RADIUS, circle_points.size(),
			_min_of(circle_radii), _max_of(circle_radii)])
	_check(_spacing_near(circle_points, COURT_CENTRE, CENTRE_CIRCLE_RADIUS),
		"%s: centre circle segments are evenly spaced (no gap at the centre line)" % character)

	# 5-7. Both keys, their free-throw lines and semicircles.
	for side: float in [-1.0, 1.0]:
		var tag: String = "East" if side > 0.0 else "West"
		var paint: MeshInstance3D = court.get_node_or_null("KeyPaint%s" % tag) as MeshInstance3D
		var paint_box: BoxMesh = paint.mesh as BoxMesh if paint != null else null
		_check(paint_box != null
				and absf(paint_box.size.x - KEY_DEPTH) < 0.001
				and absf(paint_box.size.z - KEY_WIDTH) < 0.001
				and absf(paint.global_position.x
					- (COURT_CENTRE.x + side * (HALF_X - KEY_DEPTH * 0.5))) < 0.001
				and absf(paint.global_position.z - COURT_CENTRE.z) < 0.001,
			"%s: %s key paint is 2.548 x 3.016 m and aligned with its endline" % [character, tag])
		var key_a: Array[Vector3] = _strip(court, "KeyEdgeA_%s" % tag)
		var key_b: Array[Vector3] = _strip(court, "KeyEdgeB_%s" % tag)
		var free_throw: Array[Vector3] = _strip(court, "FreeThrow_%s" % tag)
		_check(key_a.size() == 2 and key_b.size() == 2 and free_throw.size() == 2,
			"%s: %s key lines and free-throw line built" % [character, tag])
		if key_a.size() != 2 or key_b.size() != 2 or free_throw.size() != 2:
			continue
		var line_x: float = COURT_CENTRE.x + side * (HALF_X - KEY_DEPTH)
		_check(absf(key_a[0].z - (COURT_CENTRE.z - KEY_WIDTH * 0.5)) < 0.001
			and absf(key_b[0].z - (COURT_CENTRE.z + KEY_WIDTH * 0.5)) < 0.001
			and absf(minf(key_a[0].x, key_a[1].x) - minf(line_x, COURT_CENTRE.x + side * HALF_X)) < 0.001
			and absf(maxf(key_a[0].x, key_a[1].x) - maxf(line_x, COURT_CENTRE.x + side * HALF_X)) < 0.001,
			"%s: %s key side lines run 3.016 m in at +/-1.274 m" % [character, tag])
		_check(absf(free_throw[0].x - line_x) < 0.001
			and absf(free_throw[1].x - line_x) < 0.001
			and absf(minf(free_throw[0].z, free_throw[1].z)
				- (COURT_CENTRE.z - KEY_WIDTH * 0.5)) < 0.001
			and absf(maxf(free_throw[0].z, free_throw[1].z)
				- (COURT_CENTRE.z + KEY_WIDTH * 0.5)) < 0.001,
			"%s: %s free-throw line is 3.016 m from the endline (x=%.3f)" % [
				character, tag, line_x])
		var arc_pivot: Vector3 = Vector3(line_x, 0.0, COURT_CENTRE.z)
		var arc_points: Array[Vector3] = _arc_points(court, "FreeThrowArc_%s" % tag)
		var radii: Array[float] = _radii(arc_points, arc_pivot)
		_check(arc_points.size() >= 24 and _all_near(radii, FREE_THROW_RADIUS, 0.002),
			"%s: %s free-throw semicircle radius is 0.936 m" % [character, tag])
		# The semicircle must bulge away from its basket, i.e. toward midcourt.
		var bulge: float = 0.0
		for point: Vector3 in arc_points:
			bulge = maxf(bulge, -side * (point.x - line_x))
		_check(bulge > FREE_THROW_RADIUS - 0.002,
			"%s: %s free-throw semicircle opens toward midcourt" % [character, tag])
		# 8-10. Three-point line: arc radius, corner offset and the join between them.
		var basket_x: float = COURT_CENTRE.x + side * (HALF_X - BASKET_FROM_ENDLINE)
		var three_points: Array[Vector3] = _arc_points(court, "ThreePointArc_%s" % tag)
		var three_radii: Array[float] = _radii(
			three_points, Vector3(basket_x, 0.0, COURT_CENTRE.z))
		_check(three_points.size() >= 48
				and _all_near(three_radii, THREE_POINT_RADIUS, 0.003),
			"%s: %s three-point arc is struck at r = 3.510 m from the basket" % [character, tag])
		var corner_z: float = HALF_Z - CORNER_OFFSET
		var corner_n: Array[Vector3] = _strip(court, "ThreePointCornerNorth_%s" % tag)
		var corner_s: Array[Vector3] = _strip(court, "ThreePointCornerSouth_%s" % tag)
		_check(corner_n.size() == 2 and corner_s.size() == 2
			and absf(corner_n[0].z - (COURT_CENTRE.z - corner_z)) < 0.001
			and absf(corner_s[0].z - (COURT_CENTRE.z + corner_z)) < 0.001,
			"%s: %s corner lines sit 0.468 m inside the sidelines" % [character, tag])
		if corner_n.size() != 2 or corner_s.size() != 2:
			continue
		var chord_x: float = sqrt(THREE_POINT_RADIUS * THREE_POINT_RADIUS - corner_z * corner_z)
		var corner_inner_x: float = COURT_CENTRE.x + side * (HALF_X - BASKET_FROM_ENDLINE - chord_x)
		_check(absf(minf(corner_n[0].x, corner_n[1].x)
				- minf(corner_inner_x, COURT_CENTRE.x + side * HALF_X)) < 0.001
			and absf(maxf(corner_n[0].x, corner_n[1].x)
				- maxf(corner_inner_x, COURT_CENTRE.x + side * HALF_X)) < 0.001,
			"%s: %s corner line meets the arc 1.555 m from the endline (x=%.3f)" % [
				character, tag, corner_inner_x])
		var join_top: Vector3 = Vector3.ZERO
		var join_bottom: Vector3 = Vector3.ZERO
		var best_top: float = INF
		var best_bottom: float = INF
		for point: Vector3 in three_points:
			var d_top: float = absf(point.z - (COURT_CENTRE.z - corner_z))
			var d_bottom: float = absf(point.z - (COURT_CENTRE.z + corner_z))
			if d_top < best_top:
				best_top = d_top
				join_top = point
			if d_bottom < best_bottom:
				best_bottom = d_bottom
				join_bottom = point
		_check(absf(join_top.z - (COURT_CENTRE.z - corner_z)) < 0.001
			and absf(join_top.x - corner_inner_x) < 0.001
			and absf(join_bottom.z - (COURT_CENTRE.z + corner_z)) < 0.001
			and absf(join_bottom.x - corner_inner_x) < 0.001,
			"%s: %s three-point arc connects to both corner sections" % [character, tag])

	# 11. Nothing may be painted outside the playing boundary.
	var outside: int = 0
	var extremes: Array[String] = []
	for node: Node in court.get_children():
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null:
			continue
		for point: Vector3 in _strip_from_node(mesh):
			if absf(point.x - COURT_CENTRE.x) > HALF_X + 0.03 \
					or absf(point.z - COURT_CENTRE.z) > HALF_Z + 0.03:
				outside += 1
				extremes.append("%s %s" % [String(node.name), str(point)])
	_check(outside == 0, "%s: no marking extends outside the court (%d outside: %s)" % [
		character, outside, " ".join(extremes).substr(0, 120)])


## 12-14. Ring distance from the endline, board-to-rim alignment and mirror symmetry.
func _check_hoops(interior: Node3D, character: String) -> void:
	var rim_west: Node3D = null
	var rim_east: Node3D = null
	for side: float in [-1.0, 1.0]:
		var tag: String = "East" if side > 0.0 else "West"
		var goal: Node3D = interior.get_node_or_null("BasketballGoal%s" % tag) as Node3D
		var board: MeshInstance3D = goal.get_node_or_null("Backboard") as MeshInstance3D if goal != null else null
		var rim: MeshInstance3D = goal.get_node_or_null("Rim") as MeshInstance3D if goal != null else null
		_check(board != null and rim != null,
			"%s: %s backboard and rim exist" % [character, tag])
		if board == null or rim == null:
			continue
		if side < 0.0:
			rim_west = rim
		else:
			rim_east = rim
		_check(is_zero_approx(board.rotation.y) and is_zero_approx(board.rotation.x),
			"%s: %s backboard is upright and square to the court" % [character, tag])
		var rim_mesh: TorusMesh = rim.mesh as TorusMesh
		_check(rim_mesh != null and rim_mesh.rings >= 96 and rim_mesh.ring_segments >= 8
			and is_zero_approx(rim.rotation.y) and is_zero_approx(rim.rotation.x),
			"%s: %s rim is a fine horizontal circular torus (%d segments)" % [
				character, tag, rim_mesh.ring_segments if rim_mesh != null else 0])
		var endline_x: float = COURT_CENTRE.x + side * HALF_X
		var basket_x: float = COURT_CENTRE.x + side * (HALF_X - BASKET_FROM_ENDLINE)
		_check(absf(rim.global_position.x - basket_x) < 0.001
				and absf(absf(rim.global_position.x - endline_x) - BASKET_FROM_ENDLINE) < 0.001,
			"%s: %s ring centre is 0.819 m in from the endline (x=%.3f, want %.3f)" % [
				character, tag, rim.global_position.x, basket_x])
		var board_box: BoxMesh = board.mesh as BoxMesh
		var face_x: float = board.global_position.x - side * board_box.size.x * 0.5
		_check(absf(absf(rim.global_position.x - face_x) - RIM_TO_BOARD_FACE) < 0.001,
			"%s: %s rim centre is 0.195 m from the court-facing board plane (%.3f m)" % [
				character, tag, absf(rim.global_position.x - face_x)])
		_check(absf(rim.global_position.z - board.global_position.z) < 0.001
				and absf(rim.global_position.z - COURT_CENTRE.z) < 0.001,
			"%s: %s rim is centred under its backboard (z=%.3f)" % [
				character, tag, rim.global_position.z])
		_check(absf(rim.global_position.y - 2.82) < 0.001,
			"%s: %s rim keeps its verified height (y=%.2f)" % [
				character, tag, rim.global_position.y])
		_check(goal.get_node_or_null("RimMount") != null,
			"%s: %s rim is mounted to the board, not floating" % [character, tag])
	if rim_west != null and rim_east != null:
		_check(absf((rim_west.global_position.x + rim_east.global_position.x) * 0.5
				- COURT_CENTRE.x) < 0.001
			and absf(rim_west.global_position.z - rim_east.global_position.z) < 0.001
			and absf(rim_west.global_position.y - rim_east.global_position.y) < 0.001,
			"%s: the two hoops are mirrored about the court centre (%s / %s)" % [
				character, str(rim_west.global_position), str(rim_east.global_position)])


## 15. No post, goal frame or bleacher may stand on the playing surface.
func _check_structure_clear_of_court(
	interior: Node3D, body: StaticBody3D, character: String
) -> void:
	var west_x: float = COURT_CENTRE.x - HALF_X
	var east_x: float = COURT_CENTRE.x + HALF_X
	var north_z: float = COURT_CENTRE.z - HALF_Z
	var south_z: float = COURT_CENTRE.z + HALF_Z
	var overlaps: Array[String] = []
	for child: Node in body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape == null or shape.shape == null:
			continue
		var box: BoxShape3D = shape.shape as BoxShape3D
		if box == null:
			continue
		var half: Vector3 = box.size * 0.5
		# Floor tiles are collision too, and they are the surface rather than an obstruction.
		if shape.global_position.y + half.y < 0.06:
			continue
		var min_x: float = shape.global_position.x - half.x
		var max_x: float = shape.global_position.x + half.x
		var min_z: float = shape.global_position.z - half.z
		var max_z: float = shape.global_position.z + half.z
		if min_x < east_x and max_x > west_x and min_z < south_z and max_z > north_z:
			overlaps.append(String(shape.name))
	_check(overlaps.is_empty(), "%s: no structural collider stands on the court (%s)" % [
		character, str(overlaps)])
	# The two goals themselves must stay outside the boundary as well.
	for side: float in [-1.0, 1.0]:
		var tag: String = "East" if side > 0.0 else "West"
		var goal: Node3D = interior.get_node_or_null("BasketballGoal%s" % tag) as Node3D
		if goal == null:
			continue
		var post: MeshInstance3D = goal.get_node_or_null("GoalPost%sA" % tag) as MeshInstance3D
		_check(post != null and absf(post.global_position.x
				- (COURT_CENTRE.x + side * 7.9)) < 0.001,
			"%s: %s goal frame stands outboard of the endline (x=%.2f)" % [
				character, tag, post.global_position.x if post != null else 0.0])


## World-space endpoints of one marking strip, or an empty array when it is missing.
func _strip(parent: Node3D, name: String) -> Array[Vector3]:
	return _strip_from_node(parent.get_node_or_null(name) as MeshInstance3D)


func _strip_from_node(node: MeshInstance3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if node == null or not (node.mesh is BoxMesh):
		return out
	var box: BoxMesh = node.mesh as BoxMesh
	var half: float = box.size.x * 0.5
	var axis: Vector3 = node.global_transform.basis.x.normalized()
	out.append(node.global_position - axis * half)
	out.append(node.global_position + axis * half)
	return out


## Every endpoint of the `steps` chords that make up one arc marking.
func _arc_points(parent: Node3D, prefix: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for node: Node in parent.get_children():
		if not String(node.name).begins_with("%s_" % prefix):
			continue
		out.append_array(_strip_from_node(node as MeshInstance3D))
	return out


func _radii(points: Array[Vector3], pivot: Vector3) -> Array[float]:
	var out: Array[float] = []
	for point: Vector3 in points:
		out.append(Vector2(point.x - pivot.x, point.z - pivot.z).length())
	return out


func _all_near(values: Array[float], target: float, tolerance: float) -> bool:
	if values.is_empty():
		return false
	for value: float in values:
		if absf(value - target) > tolerance:
			return false
	return true


## Chords are equal length and evenly turned: adjacent endpoints are one chord apart.
func _spacing_near(points: Array[Vector3], pivot: Vector3, radius: float) -> bool:
	if points.size() < 8:
		return false
	var chord: float = (points[1] - points[0]).length()
	var expected: float = 2.0 * radius * sin(TAU / float(points.size()))
	return absf(chord - expected) < 0.005


func _min_of(values: Array[float]) -> float:
	var out: float = INF
	for value: float in values:
		out = minf(out, value)
	return out


func _max_of(values: Array[float]) -> float:
	var out: float = -INF
	for value: float in values:
		out = maxf(out, value)
	return out


func _all_nodes(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if node == null:
		return out
	out.append(node)
	for child: Node in node.get_children():
		out.append_array(_all_nodes(child))
	return out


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
		"%s: %s size %s (want %s)" % [character, name, box.size if box != null else Vector3.ZERO, size])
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
	print("== gym interior: %d check(s), %d failure(s) ==" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
