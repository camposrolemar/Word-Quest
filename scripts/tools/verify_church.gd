extends SceneTree
## Reports the as-built Church's geometry, so the roof correction is checked against numbers rather
## than against a clean log or a hopeful look at a screenshot.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_church.gd
##
## It loads the real production scene, waits for it to build itself, then prints the world-space
## bounds of every node under `Church` and the two derived quantities that decide whether the roof
## covers the walls: where the shell's underside sits at the wall plane, and whether the gable
## infill reaches the shell's own outline.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"
## From `scripts/tools/measure_roof_profile.gd`: `roof_6x8`'s bounds, its bounds centre above its
## origin, and the shell underside at the two local x values this check needs.
const ROOF_6X8_MIN_Y: float = -0.782
const ROOF_6X8_CENTRE_Y: float = 2.054
const ROOF_6X8_RIDGE_Y: float = 3.7416
## Underside at the wall plane: the 8 m church's wall plane lands at local |x| = 4.0 / 1.153212,
## where the measured profile reads -0.4422.
const ROOF_UNDERSIDE_AT_WALL: float = -0.4422
const WALL_HEIGHT: float = 3.123


func _initialize() -> void:
	var packed: PackedScene = load(SCENE_PATH)
	if packed == null:
		print("VERIFY: cannot load %s" % SCENE_PATH)
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	# A node added here has no tree yet, so the SceneTree's own signal is what has to drive the
	# frames the world needs to build itself.
	var frames: int = 0
	while frames < 12:
		await process_frame
		frames += 1
	_report(world)
	quit(0)


func _report(world: Node) -> void:
	var church: Node = world.get_node_or_null("Church")
	if church == null:
		print("VERIFY: no Church node")
		return
	print("")
	print("=== Church contents, world-space bounds ===")
	var roof_min_y: float = INF
	var roof_box: AABB = AABB()
	for child: Node in church.get_children():
		var box: AABB = _bounds_of(child)
		if box.size == Vector3.ZERO:
			print("  %-24s (no mesh)" % child.name)
			continue
		print("  %-24s size=(%6.3f, %6.3f, %6.3f)  min=(%8.3f, %7.3f, %8.3f)  max=(%8.3f, %7.3f, %8.3f)" % [
			child.name, box.size.x, box.size.y, box.size.z,
			box.position.x, box.position.y, box.position.z,
			box.end.x, box.end.y, box.end.z,
		])
		if box.size.x > 9.0 and box.size.z > 9.0:
			roof_min_y = box.position.y
			roof_box = box

	print("")
	if roof_min_y == INF:
		print("VERIFY: no roof found (expected a child more than 9 m across in x and z)")
		return
	var roof_origin_y: float = roof_min_y - ROOF_6X8_MIN_Y
	var underside_at_wall: float = roof_origin_y + ROOF_UNDERSIDE_AT_WALL
	print("=== Roof against the walls ===")
	print("  roof origin y                = %.4f m" % roof_origin_y)
	print("  shell underside at wall     = %.4f m" % underside_at_wall)
	print("  wall head                   = %.4f m" % WALL_HEIGHT)
	print("  clearance at the wall plane  = %+.4f m   (want about +0.02)" % (
		underside_at_wall - WALL_HEIGHT
	))
	print("  ridge underside             = %.4f m" % (roof_origin_y + ROOF_6X8_RIDGE_Y))
	_props_on_church_site(world, Vector2(roof_box.get_center().x, roof_box.get_center().z))
	_control_other_trim(world)


## The scattered props that stand inside the Church's own site.
##
## `_setup_props()` keeps the road, the cottage yard, the store yard, the spawn and the NPC row
## clear, but has no rule for the Church, so a fixed-seed nature prop can be dropped against its
## wall or through its gable. Listing them here makes the offender a name and a coordinate rather
## than "a tree somewhere", and gives the fix a before/after number.
##
## The site centre is taken from the built roof's own bounds rather than written down here. It was a
## hardcoded `z = 36.0` with a `z 22..50` window from the first layout, and when the journey was
## resited that window silently measured empty ground: a passing check that looked at nothing.
func _props_on_church_site(world: Node, site: Vector2) -> void:
	var props: Node = world.get_node_or_null("Props")
	if props == null:
		return
	print("")
	print("=== Props near the church (within 14 m of (%.2f, %.2f)), by distance ===" % [
		site.x, site.y,
	])
	var rows: Array = []
	for child: Node in props.get_children():
		var node3d: Node3D = child as Node3D
		if node3d == null:
			continue
		var point: Vector3 = node3d.global_position
		var offset: Vector2 = Vector2(point.x - site.x, point.z - site.y)
		if absf(offset.x) > 14.0 or absf(offset.y) > 14.0:
			continue
		var box: AABB = _bounds_of(node3d)
		rows.append([offset.length(), node3d.name, point, box])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in rows:
		var point: Vector3 = row[2]
		var box: AABB = row[3]
		print("  %-22s origin=(%6.2f, %6.2f, %6.2f)  size=(%5.2f, %5.2f, %5.2f)  y %5.2f..%5.2f" % [
			row[1], point.x, point.y, point.z, box.size.x, box.size.y, box.size.z,
			box.position.y, box.end.y,
		])
	if rows.is_empty():
		print("  (none)")

	# A wider net: anything anywhere in the world whose name says "tree", with its parent path.
	print("")
	print("=== Any node named like a tree, and where it lives ===")
	var trees: Array[Node] = []
	_gather_named(world, "tree", trees)
	for node: Node in trees:
		var node3d: Node3D = node as Node3D
		if node3d == null:
			continue
		var box: AABB = _bounds_of(node3d)
		print("  %-28s parent=%-10s origin=(%6.2f, %6.2f, %6.2f)  size=(%5.2f, %5.2f, %5.2f)" % [
			node.name, String(node.get_parent().name), node3d.global_position.x,
			node3d.global_position.y, node3d.global_position.z,
			box.size.x, box.size.y, box.size.z,
		])
	if trees.is_empty():
		print("  (none)")


## Depth-first collection of nodes whose name contains `needle`, case-insensitively.
func _gather_named(root: Node, needle: String, out: Array[Node]) -> void:
	if String(root.name).to_lower().contains(needle):
		out.append(root)
	for child: Node in root.get_children():
		_gather_named(child, needle, out)


## The five buildings that still use the shared `BuildingKit.gable_trim`, with the y range of every
## barge board and tie beam it placed.
##
## `gable_trim` used to add `base_y` to a `base_position.y` that every call site had already set to
## the gable's own base, so each barge board was drawn one whole gable height too high -- loose
## timber hanging in the air above the roof -- while the tie beam stayed correctly at the wall head.
## The correction removes that one term, so the check is that each board now straddles its own
## gable's base-to-apex span on all five, and that no board's y range has moved anywhere else.
func _control_other_trim(world: Node) -> void:
	print("")
	print("=== Control: `gable_trim` on the five buildings that still use it ===")
	for location: String in ["Cottage", "Store", "Farm", "Gymnasium", "School"]:
		var root: Node = world.get_node_or_null(location)
		if root == null:
			print("  %-12s (no such node)" % location)
			continue
		for child: Node in root.get_children():
			var name: String = String(child.name)
			if not name.contains("Barge") and not name.contains("Tie"):
				continue
			var box: AABB = _bounds_of(child)
			var role: String = "barge board" if name.contains("Barge") else "tie beam"
			print("  %-12s %-30s %-11s y %6.3f .. %6.3f" % [
				location, name, role, box.position.y, box.end.y,
			])
		# The gable infill each set of boards belongs to, for the comparison above to be read against.
		for child: Node in root.get_children():
			var infill_name: String = String(child.name)
			if not infill_name.begins_with("Gable") and not infill_name.ends_with("GableNorth") \
					and not infill_name.ends_with("GableSouth"):
				continue
			if infill_name.contains("Barge") or infill_name.contains("Tie") \
					or infill_name.ends_with("Root"):
				continue
			var infill: AABB = _bounds_of(child)
			print("  %-12s %-30s %-11s y %6.3f .. %6.3f" % [
				location, infill_name, "infill", infill.position.y, infill.end.y,
			])


## The union of every mesh under `node`, in world space.
func _bounds_of(node: Node) -> AABB:
	var union: AABB = AABB()
	var first: bool = true
	for candidate: Node in _meshes(node):
		var mesh_instance: MeshInstance3D = candidate as MeshInstance3D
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
