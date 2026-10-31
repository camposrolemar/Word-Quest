extends RefCounted
## One building's entrance, measured from the built scene.
##
## Shared by `verify_gymnasium.gd`, `verify_school.gd` and `verify_store.gd`, because the three
## buildings want the same measurements of the same kind of wall. One set of measured rules rather
## than one per building: the callers differ only in the node to look at, in which wall they walk
## through, and in the counts they expect. Those are configuration rather than code.
##
## What is measured, and why each measurement is the right one:
##
##   1. the entrance wall's tiles, one per cell. A wall mesh's bounds cover its whole cell whether or
##      not it has a hole in it, so meshes cannot tell a doorway from a wall. A *census* can: the
##      duplicated loop that put two pieces in every cell is a defect whose signature is the count per
##      cell, not the shape of any one mesh.
##   2. the free height at the centre of each cell, read from the **colliders**.
##      `BuildingKit.doorway_colliders()` gives a door wall two jambs and a lintel, leaving the
##      measured opening empty, while every other wall gets one box collider over its whole bounds.
##      So the headroom at a cell centre is the opening's own height where there is a doorway and zero
##      where there is a wall. The non-doorway cells are the control: the same measurement must read a
##      wall there, or the number for the doorway cells would mean nothing.
##   3. the threshold course (the plinth ring) against the doorways, so the learner can step over it
##      where they walk in. A course that crosses the opening is not a cosmetic problem: it carries
##      collision, and a `CharacterBody3D` with no step-up logic is stopped by 0.14 m as surely as by
##      a wall. The Store's door is on its west wall, so the ring has to be asked which band its gap
##      is on rather than trusted.
##   4. the entrance signboard, against the doorway head. A board hung across the top of the opening
##      hides the doorway it is meant to label.
##   5. the other three walls, so a correction that removed too much is caught as well.
##
## The wall is measured in its own frame -- a *tangent* along the wall and a *normal* through it --
## rather than in world x and z. The Gymnasium's and the School's entrances face south, so their
## tangent is x and their normal is z; the Store's faces west, so its tangent is z and its normal is
## x. Cells, doorway columns and the sign's span are all read in that frame, which is why one file
## can measure a wall facing either way. `entrance_axis` names the *normal*, and "z" is the default
## so the two drivers written before the Store existed are unchanged.
##
## Names are printed but never decide a check. Godot renames a duplicate sibling to `@Node3D@nnn`, so
## after eight wall tiles only the first keeps a readable name -- a name-based census read the
## gymnasium as having one doorway and one window between them.

## The measured aperture of `Wall_Plaster_Door_Flat`, in the door wall's own local frame, from
## `village_world.gd`. Written here as the expected opening rather than read back out of the code
## under test, so these checks have an independent number to fail against.
const DOOR_OPENING_HALF_WIDTH: float = 0.619
const DOOR_OPENING_HEIGHT: float = 2.082

## The walk column at a cell centre: the doorway's own width, inset from the jambs, reaching either
## side of the wall plane far enough to cross the plinth course (0.5 m out) and the wall's own
## 0.406 m depth.
const COLUMN_REACH: float = 1.2
const COLUMN_INSET: float = 0.02
const COLUMN_HEIGHT: float = 4.0

## Colliders whose top is no higher than this are things the learner walks over rather than into --
## the ground plate (top y = 0.0), the floor tiles (top y = 0.01 or 0.02) and the 0.14 m plinth
## course -- and are not headroom. The plinth has its own check; the surfaces are meant to be there.
const STEP_OVER_HEIGHT: float = 0.20

## A placed wall tile is 2.0 m across, ~3.12 m tall and 0.406 m deep: the height and the depth are
## what separate a wall from a fence, a floor, a pilaster or a roof, none of which are 2 m across
## *and* 3 m tall *and* less than 1 m deep.
const TILE_SPAN: float = 2.0
const TILE_SPAN_TOLERANCE: float = 0.3
const TILE_MIN_HEIGHT: float = 2.5
const TILE_MAX_DEPTH: float = 1.0
## And a wall tile *stands on the floor*: every wall piece is placed with its own origin on the floor
## edge, so a wall tile's base is at y = 0. A prop that floats -- a swing frame, a hanging sign, a
## basketball hoop -- is not a wall, and the School's own swing posts are 2.06 m wide and 2.52 m tall,
## which was enough to make one of them read as the nearest "wall" to the School's marker and hide the
## real front wall 5 m further on until this was filtered out.
const TILE_BASE_TOLERANCE: float = 0.05
## Two tiles are on the same wall plane when their bounds centres agree to this.
const PLANE_TOLERANCE: float = 0.05
## How far in front of the entrance wall a board still counts as *the* entrance sign. Beyond it the
## board is somewhere else on the site and its height says nothing about the doorway.
const SIGN_BAND: float = 2.0

var location_id: String = ""
var node_name: String = ""
var expected_cells: int = 0
var expected_north: int = 0
var expected_sides: int = 0
var sign_node_name: String = ""
## The entrance wall's plane normal, `"z"` or `"x"`. `"z"` is a wall on z = const with its cells
## running along x -- the two south-facing entrances this probe was written for. `"x"` is the same
## wall turned a quarter turn, for the Store's west-facing front.
var entrance_axis: String = "z"
## The entrance wall's doorway cells, counted from the low-tangent end (west for a z-facing wall,
## north for an x-facing one). Empty means the two middle cells, which is what a symmetric double
## door reads as.
var door_cells: Array[int] = []
var failures: int = 0
var checks: int = 0


func _init(config: Dictionary) -> void:
	location_id = str(config.get("location_id", ""))
	node_name = str(config.get("node_name", ""))
	expected_cells = int(config.get("expected_cells", 0))
	expected_north = int(config.get("expected_north", 0))
	expected_sides = int(config.get("expected_sides", 0))
	sign_node_name = str(config.get("sign_node_name", ""))
	entrance_axis = str(config.get("entrance_axis", "z"))
	var raw_cells: Variant = config.get("door_cells", [])
	if raw_cells is Array:
		for value: Variant in raw_cells:
			door_cells.append(int(value))
	if entrance_axis != "x":
		entrance_axis = "z"


## The world axis the wall's cells run along, and the one its plane is measured on. Indexing a
## `Vector3` by these keeps every measurement in one frame instead of duplicating each check.
func _tangent() -> int:
	return 0 if entrance_axis == "z" else 2


func _normal() -> int:
	return 2 if entrance_axis == "z" else 0


## The tangent name for printouts: the wall's cells run along this axis.
func _tangent_name() -> String:
	return "x" if entrance_axis == "z" else "z"


## A world-space box from tangent/normal spans, in whichever orientation this entrance uses.
func _box(
	t_low: float, t_high: float, n_low: float, n_high: float, y_low: float, y_high: float
) -> AABB:
	var position: Vector3 = Vector3.ZERO
	var size: Vector3 = Vector3.ZERO
	position[_tangent()] = t_low
	size[_tangent()] = t_high - t_low
	position[_normal()] = n_low
	size[_normal()] = n_high - n_low
	position.y = y_low
	size.y = y_high - y_low
	return AABB(position, size)


## Measures the building and returns the number of failed checks.
func run(world: Node) -> int:
	var building: Node = world.get_node_or_null(node_name)
	if building == null:
		fail("the %s node exists" % node_name)
		return failures
	var anchor: Vector3 = world.call("marker_anchor", location_id) as Vector3
	if anchor == Vector3.ZERO:
		fail("'%s' has a marker anchor" % location_id)
		return failures
	var along_x: Array[Dictionary] = []
	var along_z: Array[Dictionary] = []
	print("")
	print("=== %s wall tiles (2 m across, 3 m tall, under 1 m deep), by bounds ===" % node_name)
	for child: Node in building.get_children():
		var node3d: Node3D = child as Node3D
		if node3d == null:
			continue
		var box: AABB = bounds_of(node3d)
		if box.size == Vector3.ZERO:
			continue
		var entry: Dictionary = {"node": child, "box": box, "name": String(child.name)}
		if box.size.y <= TILE_MIN_HEIGHT or box.size.y > 9.0:
			continue
		if absf(box.position.y) > TILE_BASE_TOLERANCE:
			continue
		if absf(box.size.x - TILE_SPAN) <= TILE_SPAN_TOLERANCE and box.size.z < TILE_MAX_DEPTH:
			along_x.append(entry)
		elif absf(box.size.z - TILE_SPAN) <= TILE_SPAN_TOLERANCE and box.size.x < TILE_MAX_DEPTH:
			along_z.append(entry)
	for entry: Dictionary in along_x:
		var box: AABB = entry["box"]
		print("  along x  %-28s x %8.3f..%8.3f  y %7.3f..%7.3f  z %9.3f..%9.3f" % [
			entry["name"], box.position.x, box.end.x, box.position.y, box.end.y,
			box.position.z, box.end.z,
		])
	for entry: Dictionary in along_z:
		var box: AABB = entry["box"]
		print("  along z  %-28s x %8.3f..%8.3f  y %7.3f..%7.3f  z %9.3f..%9.3f" % [
			entry["name"], box.position.x, box.end.x, box.position.y, box.end.y,
			box.position.z, box.end.z,
		])
	# The entrance wall is the tiled plane nearest the marker, which is the one the learner walks to.
	# The tiles whose tangent is the entrance axis are the ones on planes of the normal axis, so this
	# picks the right pair of planes for either orientation.
	var along_t: Array[Dictionary] = along_x if entrance_axis == "z" else along_z
	var along_n: Array[Dictionary] = along_z if entrance_axis == "z" else along_x
	if along_t.is_empty():
		fail("the entrance wall has wall tiles")
		return failures
	var entrance_n: float = (along_t[0]["box"] as AABB).get_center()[_normal()]
	for entry: Dictionary in along_t:
		var centre_n: float = (entry["box"] as AABB).get_center()[_normal()]
		if absf(centre_n - anchor[_normal()]) < absf(entrance_n - anchor[_normal()]):
			entrance_n = centre_n
	var on_plane: Array[Dictionary] = []
	for entry: Dictionary in along_t:
		if absf((entry["box"] as AABB).get_center()[_normal()] - entrance_n) <= PLANE_TOLERANCE:
			on_plane.append(entry)
	on_plane.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["box"] as AABB).get_center()[_tangent()] < (b["box"] as AABB).get_center()[_tangent()]
	)
	var span: Vector2 = _span_t(on_plane)
	var cells: int = int(round((span.y - span.x) / TILE_SPAN))
	print("")
	print("=== Entrance wall plane: %s = %.3f, %s %.3f..%.3f ===" % [
		entrance_axis, entrance_n, _tangent_name(), span.x, span.y,
	])
	print("  %d wall tiles across %d cells of %.2f m" % [
		on_plane.size(), cells, (span.y - span.x) / float(maxi(cells, 1)),
	])
	check("the entrance wall reads as %d cells (found %d)" % [expected_cells, cells],
		cells == expected_cells)
	if cells != expected_cells:
		return failures
	_check_entrance_cells(on_plane, span, cells)
	# The doorway cells are configuration where a building's front is not symmetric -- the Store has
	# one door in three cells -- and otherwise the two middle ones, which is where the Gymnasium's
	# `is_door = (i == 3 or i == 4)` of eight and the School's `(i == 1 or i == 2)` of four sit. How
	# many of them there are is not a check of its own: which cells are doorways is decided below, by
	# measuring the headroom.
	var doorways: Array[int] = []
	if door_cells.is_empty():
		doorways = [cells / 2 - 1, cells / 2]
	else:
		for index: int in door_cells:
			if index < 0 or index >= cells:
				fail("doorway cell %d is on the entrance wall's %d cells" % [index, cells])
				continue
			doorways.append(index)
	_check_doorways(world, anchor, entrance_n, span, cells, doorways)
	_check_plinth(building, entrance_n, span, cells, doorways)
	_check_sign(building, entrance_n, span, cells, doorways)
	_check_control_planes(along_t, along_n, entrance_n)
	return failures


## One wall tile per cell on the entrance wall.
func _check_entrance_cells(on_plane: Array[Dictionary], span: Vector2, cells: int) -> void:
	print("")
	print("=== Entrance wall cells ===")
	var width: float = (span.y - span.x) / float(cells)
	var over: int = 0
	for i: int in cells:
		var low: float = span.x + float(i) * width
		var high: float = low + width
		var names: Array[String] = []
		for entry: Dictionary in on_plane:
			var box: AABB = entry["box"]
			var centre: float = box.get_center()[_tangent()]
			if centre >= low and centre < high:
				names.append(String(entry["name"]))
		if names.size() > 1:
			over += 1
		print("  cell %d  %s %8.3f..%8.3f  %d tile(s): %s" % [
			i + 1, _tangent_name(), low, high, names.size(), _list(names),
		])
	check("every cell of the entrance wall carries one tile (cells with more: %d)" % over,
		over == 0)


## The free height at each cell centre, and the colliders that set it.
func _check_doorways(
	world: Node, anchor: Vector3, entrance_n: float, span: Vector2, cells: int, doorways: Array[int]
) -> void:
	print("")
	print("=== Free height at each cell centre, from the colliders ===")
	var colliders: Array[Dictionary] = _all_colliders(world)
	var width: float = (span.y - span.x) / float(cells)
	var half_width: float = DOOR_OPENING_HALF_WIDTH - COLUMN_INSET
	var headroom: Array[float] = []
	for i: int in cells:
		var centre_t: float = span.x + (float(i) + 0.5) * width
		var column: AABB = _box(
			centre_t - half_width, centre_t + half_width,
			entrance_n - COLUMN_REACH, entrance_n + COLUMN_REACH,
			0.0, COLUMN_HEIGHT
		)
		var lowest: float = COLUMN_HEIGHT
		var hits: Array[String] = []
		for entry: Dictionary in colliders:
			var box: AABB = entry["box"]
			if box.end.y <= STEP_OVER_HEIGHT:
				continue
			if not overlaps(box, column):
				continue
			hits.append("%s y %.3f..%.3f" % [entry["name"], box.position.y, box.end.y])
			lowest = minf(lowest, maxf(box.position.y, 0.0))
		headroom.append(lowest)
		print("  cell %d  %s %8.3f..%8.3f  free height %6.3f m  %s" % [
			i + 1, _tangent_name(), span.x + float(i) * width, span.x + float(i + 1) * width,
			lowest, _list(hits),
		])
	for index: int in doorways:
		check("cell %d is a walkable doorway (free height %.3f m, want %.3f)" % [
			index + 1, headroom[index], DOOR_OPENING_HEIGHT,
		], headroom[index] >= DOOR_OPENING_HEIGHT - 0.01)
	# Control: the same measurement on the other cells must read a wall, or the numbers above would
	# mean nothing.
	var walls: int = 0
	var walled: int = 0
	for i: int in cells:
		if doorways.has(i):
			continue
		walls += 1
		if headroom[i] <= 0.01:
			walled += 1
	print("")
	print("  control: %d of %d non-doorway cells read as solid (free height 0 m)" % [walled, walls])
	check("the measurement still reads a wall where a window is (%d of %d)" % [walled, walls],
		walled == walls)
	print("")
	print("  marker '%s' anchor: (%.2f, %.2f, %.2f)" % [
		location_id, anchor.x, anchor.y, anchor.z,
	])
	print("  entrance wall plane: %s = %.3f  (%.2f m from the marker along %s)" % [
		entrance_axis, entrance_n, entrance_n - anchor[_normal()], entrance_axis,
	])


## The plinth ring, against the doorways. Measured from the plinth's own nodes and given the
## doorway's full height, because the course is only 0.14 m high and would slip under the walk column
## above entirely.
func _check_plinth(
	building: Node, entrance_n: float, span: Vector2, cells: int, doorways: Array[int]
) -> void:
	print("")
	print("=== Threshold course (plinth ring) against the doorways ===")
	var pieces: Array[Node] = []
	_gather_named(building, "plinth", pieces)
	if pieces.is_empty():
		fail("the plinth ring was built under the %s" % node_name)
		return
	var boxes: Array[AABB] = []
	for node: Node in pieces:
		var box: AABB = bounds_of(node)
		boxes.append(box)
		print("  %-24s x %8.3f..%8.3f  y %6.3f..%6.3f  z %9.3f..%9.3f" % [
			node.name, box.position.x, box.end.x, box.position.y, box.end.y,
			box.position.z, box.end.z,
		])
	var width: float = (span.y - span.x) / float(cells)
	var half_width: float = DOOR_OPENING_HALF_WIDTH - COLUMN_INSET
	for index: int in doorways:
		var centre_t: float = span.x + (float(index) + 0.5) * width
		var doorway: AABB = _box(
			centre_t - half_width, centre_t + half_width,
			entrance_n - COLUMN_REACH, entrance_n + COLUMN_REACH,
			-0.10, DOOR_OPENING_HEIGHT + 0.10
		)
		var blockers: Array[String] = []
		var low_side: float = -INF
		var high_side: float = INF
		for i: int in boxes.size():
			var box: AABB = boxes[i]
			if overlaps(box, doorway):
				blockers.append(String(pieces[i].name))
			# Clearance is only meaningful for a course on the doorway's own band.
			if box.position[_normal()] < doorway.end[_normal()] \
					and box.end[_normal()] > doorway.position[_normal()]:
				if box.end[_tangent()] <= doorway.position[_tangent()]:
					low_side = maxf(low_side, box.end[_tangent()])
				elif box.position[_tangent()] >= doorway.end[_tangent()]:
					high_side = minf(high_side, box.position[_tangent()])
		print("  cell %d  %s %8.3f..%8.3f  threshold course in the doorway: %s" % [
			index + 1, _tangent_name(), doorway.position[_tangent()],
			doorway.end[_tangent()], _list(blockers),
		])
		print("    clearance below the doorway %s, above it %s" % [
			"none on this band" if low_side == -INF else "%+.3f m" % (doorway.position[_tangent()] - low_side),
			"none on this band" if high_side == INF else "%+.3f m" % (high_side - doorway.end[_tangent()]),
		])
		check("cell %d clears the threshold course" % [index + 1], blockers.is_empty())


## The entrance signboard's bottom edge, against the head of the doorways it labels.
##
## A board hung across the top of a 2.082 m opening hides the doorway: the Church's sign was raised to
## sit above its doorway instead of across it, and the Gymnasium's was measured at 1.400..2.600 m,
## i.e. 0.682 m into the opening. The check only applies to a board actually standing at the entrance
## wall; a board elsewhere on the site is reported with its position and is not a failure.
func _check_sign(
	building: Node, entrance_n: float, span: Vector2, cells: int, doorways: Array[int]
) -> void:
	if sign_node_name.is_empty():
		return
	var pieces: Array[Node] = []
	_gather_named(building, sign_node_name.to_lower(), pieces)
	print("")
	print("=== Entrance signboard against the doorway head (%.3f m) ===" % DOOR_OPENING_HEIGHT)
	if pieces.is_empty():
		print("  (no node named like '%s' under the %s)" % [sign_node_name, node_name])
		return
	var at_entrance: Array[AABB] = []
	for node: Node in pieces:
		var box: AABB = bounds_of(node)
		print("  %-24s x %8.3f..%8.3f  y %7.3f..%7.3f  z %9.3f..%9.3f  (%+.2f m from the wall)" % [
			node.name, box.position.x, box.end.x, box.position.y, box.end.y,
			box.position.z, box.end.z, box.get_center()[_normal()] - entrance_n,
		])
		if absf(box.get_center()[_normal()] - entrance_n) <= SIGN_BAND:
			at_entrance.append(box)
	if at_entrance.is_empty():
		print("  the board is not on the entrance wall, so its height is not a doorway clearance")
		print("  and this is not checked here")
		return
	var width: float = (span.y - span.x) / float(cells)
	for box: AABB in at_entrance:
		# Only the doorway cells the board actually spans: over a window cell the same height would
		# be compared against an opening that is not there.
		var over_doorway: int = 0
		for index: int in doorways:
			var low: float = span.x + float(index) * width
			if box.end[_tangent()] <= low or box.position[_tangent()] >= low + width:
				continue
			over_doorway += 1
			check("the sign above cell %d starts at %.3f m, clear of the %.3f m doorway head" % [
				index + 1, box.position.y, DOOR_OPENING_HEIGHT,
			], box.position.y >= DOOR_OPENING_HEIGHT - 0.02)
		if over_doorway == 0:
			print("  the board spans no doorway cell, so it hides no doorway")


## The walls the correction must not have touched.
func _check_control_planes(
	along_t: Array[Dictionary], along_n: Array[Dictionary], entrance_n: float
) -> void:
	print("")
	print("=== Control: the other three walls ===")
	var opposite: int = 0
	for entry: Dictionary in along_t:
		if absf((entry["box"] as AABB).get_center()[_normal()] - entrance_n) > PLANE_TOLERANCE:
			opposite += 1
	print("  wall opposite the entrance: %d tiles (want %d)" % [opposite, expected_north])
	print("  the two walls beside it: %d tiles (want %d)" % [along_n.size(), expected_sides * 2])
	check("the wall opposite the entrance is intact", opposite == expected_north)
	check("both side walls are intact", along_n.size() == expected_sides * 2)


func _span_t(entries: Array[Dictionary]) -> Vector2:
	var low: float = INF
	var high: float = -INF
	for entry: Dictionary in entries:
		var box: AABB = entry["box"]
		low = minf(low, box.position[_tangent()])
		high = maxf(high, box.end[_tangent()])
	return Vector2(low, high)


## Every collider in the world, as a world-space box.
func _all_colliders(world: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var colliders: Array[Node] = []
	_gather_of_class(world, "CollisionShape3D", colliders)
	for node: Node in colliders:
		var collider: CollisionShape3D = node as CollisionShape3D
		if collider == null or collider.shape == null:
			continue
		var body: Node = collider.get_parent()
		out.append({
			"name": "%s/%s" % ["" if body == null else body.name, collider.shape.get_class()],
			"box": _shape_box(collider),
		})
	return out


## Overlap with a sliver of tolerance, so a face that merely touches the volume is not a hit.
func overlaps(a: AABB, b: AABB) -> bool:
	const EPSILON: float = 0.01
	var shrunk: AABB = AABB(
		a.position + Vector3.ONE * EPSILON,
		Vector3(
			maxf(a.size.x - EPSILON * 2.0, 0.0),
			maxf(a.size.y - EPSILON * 2.0, 0.0),
			maxf(a.size.z - EPSILON * 2.0, 0.0)
		)
	)
	return shrunk.intersects(b)


## A collider's world-space bounds, from its own shape. The primitives are read directly because the
## debug mesh of a `ConcavePolygonShape3D` is thousands of triangles and a box is all this needs.
func _shape_box(collider: CollisionShape3D) -> AABB:
	var shape: Shape3D = collider.shape
	var local: AABB = AABB()
	if shape is BoxShape3D:
		var box: BoxShape3D = shape
		local = AABB(-box.size * 0.5, box.size)
	elif shape is CapsuleShape3D:
		var capsule: CapsuleShape3D = shape
		local = AABB(
			Vector3(-capsule.radius, -capsule.height * 0.5, -capsule.radius),
			Vector3(capsule.radius * 2.0, capsule.height, capsule.radius * 2.0)
		)
	elif shape is CylinderShape3D:
		var cylinder: CylinderShape3D = shape
		local = AABB(
			Vector3(-cylinder.radius, -cylinder.height * 0.5, -cylinder.radius),
			Vector3(cylinder.radius * 2.0, cylinder.height, cylinder.radius * 2.0)
		)
	elif shape is SphereShape3D:
		var sphere: SphereShape3D = shape
		local = AABB(-Vector3.ONE * sphere.radius, Vector3.ONE * sphere.radius * 2.0)
	else:
		var debug: Mesh = shape.get_debug_mesh()
		if debug != null:
			local = debug.get_aabb()
	return _world_box(collider.global_transform, local)


## A local AABB in world space, by transforming all eight corners: correct for a rotated collider,
## which transforming the box itself is not.
func _world_box(transform: Transform3D, local: AABB) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for i: int in 8:
		var corner: Vector3 = local.position + Vector3(
			local.size.x * float(i & 1),
			local.size.y * float((i >> 1) & 1),
			local.size.z * float((i >> 2) & 1)
		)
		var point: Vector3 = transform * corner
		if first:
			box = AABB(point, Vector3.ZERO)
			first = false
		else:
			box = box.expand(point)
	return box


## The union of every mesh under `node`, in world space.
func bounds_of(node: Node) -> AABB:
	var union: AABB = AABB()
	var first: bool = true
	for candidate: Node in _meshes(node):
		var mesh_instance: MeshInstance3D = candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var box: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		if first:
			union = box
			first = false
		else:
			union = union.merge(box)
	return union


func _meshes(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if node is MeshInstance3D:
		out.append(node)
	for child: Node in node.get_children():
		out.append_array(_meshes(child))
	return out


func _gather_named(root: Node, needle: String, out: Array[Node]) -> void:
	if String(root.name).to_lower().contains(needle):
		out.append(root)
	for child: Node in root.get_children():
		_gather_named(child, needle, out)


func _gather_of_class(root: Node, type_name: String, out: Array[Node]) -> void:
	if root.is_class(type_name):
		out.append(root)
	for child: Node in root.get_children():
		_gather_of_class(child, type_name, out)


func _list(names: Array) -> String:
	return "(none)" if names.is_empty() else ", ".join(names)


func check(what: String, passed: bool) -> void:
	checks += 1
	if passed:
		print("  PASS  %s" % what)
		return
	failures += 1
	print("  FAIL  %s" % what)


func fail(what: String) -> void:
	check(what, false)
