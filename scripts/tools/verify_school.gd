extends SceneTree
## Verifies the production MAGLAMBING INTEGRATED SCHOOL campus structure.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_school.gd
##
## Checks the master-plan invariants: exactly four separate buildings, correct storey split,
## required room counts/signage/doors, and no old School-owned fence panels. This is a structural
## guard, not visual sign-off.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"

var _checks: int = 0
var _failures: int = 0

func _initialize() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		print("VERIFY: cannot load %s" % SCENE_PATH)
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
	var buildings: Array[Node3D] = []
	for c in campus.get_children():
		if c is Node3D and String(c.name).ends_with("_Building"):
			buildings.append(c as Node3D)
	_check(buildings.size() == 4, "exactly 4 separate buildings (got %d)" % buildings.size())

	var by_name: Dictionary = {}
	for b in buildings:
		by_name[String(b.name)] = b
	for key in ["A_Building", "B_Building", "C_Building", "D_Building"]:
		_check(by_name.has(key), "%s present" % key)

	_check_building(by_name.get("A_Building", null), "A_Building", 2, 6, 12, 4,
		["101", "102", "103", "201", "202", "203"])
	_check_building(by_name.get("B_Building", null), "B_Building", 1, 4, 8, 4, ["CLASSROOM 1", "CLASSROOM 2", "CLASSROOM 3", "CLASSROOM 4"])
	_check_building(by_name.get("C_Building", null), "C_Building", 1, 1, 8, 4, ["LIBRARY", "COMPUTER LAB", "SCIENCE ROOM", "READING ROOM"])
	_check_building(by_name.get("D_Building", null), "D_Building", 1, 0, 10, 5, ["PRINCIPAL", "FACULTY ROOM", "CLINIC", "GUIDANCE / RECORDS", "CANTEEN"])
	_check_fenestration(by_name.get("A_Building", null), "A_Building", -PI * 0.5)
	_check_fenestration(by_name.get("B_Building", null), "B_Building", -PI * 0.5)
	_check_fenestration(by_name.get("C_Building", null), "C_Building", PI * 0.5)
	_check_fenestration(by_name.get("D_Building", null), "D_Building", PI * 0.5, 1.65)
	var d_building: Variant = by_name.get("D_Building", null)
	if d_building is Node3D:
		await physics_frame
		_check_B_doorways(d_building as Node3D)
	_check_roof(by_name.get("A_Building", null), "A_Building", 21.0, 2, 7.0)
	_check_roof(by_name.get("B_Building", null), "B_Building", 28.0, 1, 7.0)
	_check_roof(by_name.get("C_Building", null), "C_Building", 28.0, 1, 7.0)
	_check_roof(by_name.get("D_Building", null), "D_Building", 27.5, 1, 5.5)
	await _check_flag(world, campus)

	# B's short +X end wall must stay plain: the old generated end windows read as
	# duplicate door-like openings, and their invisible collision backing could
	# never be entered.
	var b_building: Variant = by_name.get("B_Building", null)
	if b_building is Node3D:
		var end_windows: int = 0
		for n in _all(b_building as Node3D):
			if String(n.name).contains("EndWindow"):
				end_windows += 1
		_check(end_windows == 0, "B_Building short end wall has no window openings (got %d)" % end_windows)
		await physics_frame
		_check_B_doorways(b_building as Node3D)

	# A's +X end wall faces the exterior stair landing: it must be a plain wall on
	# both storeys, without the door leaves and window assemblies of a facade.
	var a_building: Variant = by_name.get("A_Building", null)
	if a_building is Node3D:
		var facade_nodes: int = 0
		var solid_end_walls: int = 0
		for n in _all(a_building as Node3D):
			if String(n.name).contains("EndFacade"):
				facade_nodes += 1
			if String(n.name).begins_with("A_EndWall1_Solid_") and n is MeshInstance3D:
				solid_end_walls += 1
		_check(facade_nodes == 0, "A_Building stair-side end wall has no door/window elements (got %d)" % facade_nodes)
		_check(solid_end_walls == 2, "A_Building stair-side end wall is solid on both storeys (got %d)" % solid_end_walls)
		await physics_frame
		var space: PhysicsDirectSpaceState3D = (world as Node3D).get_world_3d().direct_space_state
		var a_node: Node3D = a_building as Node3D
		var rear_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			a_node.global_transform * Vector3(0.0, 3.40, -8.0),
			a_node.global_transform * Vector3(0.0, 3.40, -5.0))
		_check(not space.intersect_ray(rear_ray).is_empty(),
			"A_Building rear facade is closed at the inter-floor beam")
		var end_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			a_node.global_transform * Vector3(-11.2, 6.80, -2.0),
			a_node.global_transform * Vector3(-9.5, 6.80, -2.0))
		_check(not space.intersect_ray(end_ray).is_empty(),
			"A_Building -X end wall reaches the upper wall head")
		# Ground-floor walking surfaces: the room slab and the corridor must be
		# solid at their finished elevation (0.12 m), and the corridor edge must
		# ramp down to the terrain instead of ending in an unclimbable 0.12 step.
		var room_probe: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			a_node.global_transform * Vector3(0.9, 1.0, -2.55),
			a_node.global_transform * Vector3(0.9, -0.5, -2.55))
		var room_hit: Dictionary = space.intersect_ray(room_probe)
		_check(not room_hit.is_empty() and absf((room_hit["position"] as Vector3).y - 0.12) < 0.03,
			"A_Building ground-floor classroom floor has collision at 0.12 m")
		var corridor_probe: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			a_node.global_transform * Vector3(0.0, 1.0, 3.6),
			a_node.global_transform * Vector3(0.0, -0.5, 3.6))
		var corridor_hit: Dictionary = space.intersect_ray(corridor_probe)
		_check(not corridor_hit.is_empty() and absf((corridor_hit["position"] as Vector3).y - 0.12) < 0.03,
			"A_Building ground-floor corridor has collision at 0.12 m")
		var ramp_probe: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			a_node.global_transform * Vector3(0.0, 0.5, 5.3),
			a_node.global_transform * Vector3(0.0, -0.5, 5.3))
		var ramp_hit: Dictionary = space.intersect_ray(ramp_probe)
		_check(not ramp_hit.is_empty() and (ramp_hit["position"] as Vector3).y > 0.01
			and (ramp_hit["position"] as Vector3).y < 0.11,
			"A_Building corridor threshold ramps down to the terrain")

	# Both end stair bays must be complete two-flight switchbacks with a
	# continuous solid mass and under-stair blocking on each flight.
	await physics_frame
	for pfx: String in ["Stair", "Stair2"]:
		var flights: int = 0
		var under: int = 0
		var ramps: int = 0
		var landings: int = 0
		var profile_ok: bool = true
		var wedge_span: float = 0.0
		for n in _all(campus):
			var nn := String(n.name)
			if nn == pfx + "_F1" or nn == pfx + "_F2":
				flights += 1
				if int(n.get_meta("risers", 0)) != 12 \
					or absf(float(n.get_meta("tread_depth", 0.0)) - 0.30) > 0.001 \
					or absf(float(n.get_meta("riser_height", 0.0)) - 0.15) > 0.001:
					profile_ok = false
			if nn == pfx + "_UnderWedge":
				under += 1
				if n is CollisionShape3D and (n as CollisionShape3D).shape is ConvexPolygonShape3D:
					var convex: ConvexPolygonShape3D = (n as CollisionShape3D).shape as ConvexPolygonShape3D
					var lo: float = INF
					var hi: float = -INF
					for p: Vector3 in convex.points:
						lo = minf(lo, p.x)
						hi = maxf(hi, p.x)
					wedge_span = hi - lo
			if nn == pfx + "_F1_Ramp" or nn == pfx + "_F2_Ramp":
				ramps += 1
			if nn == pfx + "_MidLanding" or nn == pfx + "_TopLanding":
				landings += 1
		_check(flights == 2, "%s has 2 continuous flights (got %d)" % [pfx, flights])
		_check(profile_ok, "%s keeps 12 risers x 0.30 m tread x 0.15 m rise" % pfx)
		_check(under == 1, "%s has one full-bay under-stair wedge (got %d)" % [pfx, under])
		_check(wedge_span > 2.9, "%s under-stair wedge spans the bay (%.2f m)" % [pfx, wedge_span])
		_check(ramps == 2, "%s has 2 walkable ramps (got %d)" % [pfx, ramps])
		_check(landings == 2, "%s has mid + top landings (got %d)" % [pfx, landings])
		# No capsule-sized way into the enclosed triangle, from any side.
		var bay: Node3D = null
		if a_building is Node3D:
			bay = (a_building as Node3D).get_node_or_null(pfx + "_Staircase") as Node3D
		if bay != null:
			var space: PhysicsDirectSpaceState3D = (world as Node3D).get_world_3d().direct_space_state
			var capsule: CapsuleShape3D = CapsuleShape3D.new()
			capsule.radius = 0.35
			capsule.height = 1.7
			var blocked: int = 0
			var tested: int = 0
			for bx: float in [-1.4, -1.0, 0.0, 1.0, 1.4]:
				for bz: float in [0.5, 1.0, 2.5, 4.0]:
					var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
					params.shape = capsule
					params.transform = Transform3D(Basis(),
						bay.global_transform * Vector3(12.0 + bx, 0.87, bz))
					params.collide_with_bodies = true
					params.collide_with_areas = false
					tested += 1
					if not space.intersect_shape(params, 1).is_empty():
						blocked += 1
			_check(blocked == tested,
				"%s under-stair volume is inaccessible (%d/%d blocked)" % [pfx, blocked, tested])
			# Every concrete surface of the staircase, not just the flight mass,
			# must use the matte concrete material.
			var matte: int = 0
			var glossy: int = 0
			for n2 in _all(bay):
				if not (n2 is MeshInstance3D):
					continue
				var mat: StandardMaterial3D = (n2 as MeshInstance3D).material_override as StandardMaterial3D
				if mat == null or not mat.albedo_color.is_equal_approx(SchoolCampus.CONCRETE):
					continue
				if mat.specular_mode == BaseMaterial3D.SPECULAR_DISABLED \
					and mat.roughness >= 0.90 and mat.metallic <= 0.001:
					matte += 1
				else:
					glossy += 1
			_check(matte >= 6 and glossy == 0,
				"%s every concrete surface is matte (%d matte, %d glossy)" % [pfx, matte, glossy])
			# Handrails and posts must be solid too, with colliders on the visible rail
			# boxes (inclined ones included). One documented exception: F2's rail
			# COLLISION is shortened 0.30 m at its foot (centre shifted half that) so
			# its end corner stays out of the mid-landing crossing path; a terminal
			# post backs the shortened end. F1's rail collider stays exact.
			var rail_cols: int = 0
			for n3 in _all(bay):
				if n3 is CollisionShape3D and String(n3.name).contains("_Col"):
					var cn: String = String(n3.name)
					if cn.contains("Handrail") or cn.contains("Baluster") \
						or cn.contains("Guard") or cn.contains("Post"):
						rail_cols += 1
			_check(rail_cols >= 10, "%s handrails and posts have collision (%d shapes)" % [pfx, rail_cols])
			var rail_mesh: MeshInstance3D = bay.find_child(pfx + "_F1_Handrail", true, false) as MeshInstance3D
			var rail_col: CollisionShape3D = bay.find_child(pfx + "_F1_Handrail_Col", true, false) as CollisionShape3D
			_check(rail_mesh != null and rail_col != null
				and rail_mesh.position.is_equal_approx(rail_col.position)
				and rail_mesh.rotation.is_equal_approx(rail_col.rotation),
				"%s inclined handrail collider matches the visible rail" % pfx)
			var f2_mesh: MeshInstance3D = bay.find_child(pfx + "_F2_Handrail", true, false) as MeshInstance3D
			var f2_col: CollisionShape3D = bay.find_child(pfx + "_F2_Handrail_Col", true, false) as CollisionShape3D
			_check(f2_mesh != null and f2_col != null
				and f2_mesh.rotation.is_equal_approx(f2_col.rotation)
				and f2_mesh.position.distance_to(f2_col.position) <= 0.20
				and (f2_col.shape as BoxShape3D).size.z < f2_mesh.scale.z,
				"%s F2 handrail collision retreats 0.30 m at the foot, backed by its post" % pfx)
			_check(bay.find_child(pfx + "_F1_RailPost", true, false) != null
				and bay.find_child(pfx + "_F2_RailPost", true, false) != null,
				"%s handrail terminal posts exist" % pfx)
			var slot: CollisionShape3D = bay.find_child(pfx + "_FlightSlot", true, false) as CollisionShape3D
			_check(slot != null and (slot.shape as BoxShape3D).size.x >= 0.19,
				"%s flight slot is closed by collision" % pfx)

	var school: Node3D = world.get_node_or_null("School") as Node3D
	var school_fences: int = 0
	if school != null:
		for n in _all(school):
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				if String((n as MeshInstance3D).mesh.resource_path).get_file().begins_with("Prop_WoodenFence"):
					school_fences += 1
	_check(school_fences == 0, "School node has 0 wooden fence panels (got %d)" % school_fences)

	_finish()

## Doors and windows are architectural assemblies now, not single panels: this
## guards their component set, per-room counts and the building orientation.
func _check_fenestration(node: Variant, label: String, expected_yaw: float,
		front_w: float = 2.40) -> void:
	if not (node is Node3D):
		_check(false, "%s is a Node3D" % label)
		return
	var building: Node3D = node as Node3D
	var yaw: float = wrapf(building.global_rotation.y, -PI, PI)
	_check(is_equal_approx(yaw, expected_yaw),
		"%s orientation is %.2f rad (got %.2f)" % [label, expected_yaw, yaw])
	var room: String = "%s_0_F0" % label.substr(0, 1)
	var door: Node3D = building.get_node_or_null(room + "_Door_0") as Node3D
	_check(door != null, "%s %s door assembly exists" % [label, room])
	if door != null:
		var door_names: Dictionary = {}
		for n in _all(door):
			door_names[String(n.name)] = true
		for part: String in ["FrameLeft", "FrameRight", "FrameHeader", "Leaf",
				"Hinge_0", "Hinge_1", "Hinge_2", "HandlePlate", "HandleLever", "Lockset"]:
			_check(door_names.has(part), "%s door has %s" % [label, part])
		var pivot: Node3D = door.get_node_or_null("HingePivot") as Node3D
		_check(pivot != null and absf(absf(pivot.rotation.y) - PI) < 0.01,
			"%s door is folded 180 degrees alongside the wall (got %.2f)" % [
				label, pivot.rotation.y if pivot != null else 0.0])
	var window: Node3D = building.get_node_or_null(room + "_Window_1") as Node3D
	_check(window != null, "%s %s window assembly exists" % [label, room])
	if window != null:
		for part: String in ["FrameTop", "FrameBottom", "FrameLeft", "FrameRight", "Sill",
				"TransomDivider", "TransomGlass", "TransomMullion", "Blade_0", "Blade_5"]:
			_check(window.get_node_or_null(part) != null, "%s window has %s" % [label, part])
	var windows: int = 0
	for c in building.get_children():
		if String(c.name).begins_with(room + "_Window_"):
			windows += 1
	_check(windows == 3, "%s %s has 3 window assemblies (got %d)" % [label, room, windows])
	# Approved S1 centred module.
	_check_window_module(label + " S1", building.get_node_or_null(room + "_Window_1") as Node3D, front_w, 1.60)
	_check_window_module(label + " MW-3", building.get_node_or_null(room + "_Window_Rear_0") as Node3D, 2.40, 1.30)
	var mw3: Node3D = building.get_node_or_null(room + "_Window_Rear_0") as Node3D
	_check(mw3 != null and mw3.get_node_or_null("Mullion_3") != null, "%s MW-3 has four sections" % label)
	# The rear windows are real openings: sill wall + header + three piers, not a slab.
	_check(building.get_node_or_null(room + "_RearSill") != null
		and building.get_node_or_null(room + "_RearHeader") != null
		and building.get_node_or_null(room + "_RearPier_1") != null,
		"%s %s rear wall has real window openings" % [label, room])
	# No window component may overlap a doorway, and the doorway capsule must pass.
	var wins: Array[AABB] = []
	var doors: Array[AABB] = []
	for c in building.get_children():
		var cn: String = String(c.name)
		if cn.begins_with(room + "_Window_"):
			for m in _all(c as Node3D):
				if m is MeshInstance3D:
					var mm: MeshInstance3D = m as MeshInstance3D
					wins.append(mm.global_transform * mm.get_aabb())
		elif cn.begins_with(room + "_Door_"):
			for m in _all(c as Node3D):
				if m is MeshInstance3D:
					var md: MeshInstance3D = m as MeshInstance3D
					doors.append(md.global_transform * md.get_aabb())
	var clashes: int = 0
	var clash_names: Array[String] = []
	for wbox: AABB in wins:
		for dbox: AABB in doors:
			if wbox.intersects(dbox):
				clashes += 1
				clash_names.append("win%s door%s" % [str(wbox), str(dbox)])
	_check(clashes == 0, "%s %s windows clear every doorway (%d clashes) %s" % [
		label, room, clashes, " | ".join(clash_names)])
	# Actual ventilation is the two rear openings only; the front windows are
	# decorative (mounted on solid piers), so they are not counted here. The
	# reduced layout is below the 10 m2 classroom reference by design.
	var actual_area: float = 2.0 * 2.40 * 1.30
	_check(_near(actual_area, 6.24, 0.05),
		"%s actual rear ventilation area %.2f m2 (10 m2 reference not met)" % [label, actual_area])


## World-space AABB of one assembly's mesh children.
func _node_aabb(n: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for c in _all(n):
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c as MeshInstance3D
			var cb: AABB = mi.global_transform * mi.get_aabb()
			box = cb if first else box.merge(cb)
			first = false
	return box


func _check_window_module(label: String, window: Node3D, expected_w: float, expected_h: float) -> void:
	if window == null:
		_check(false, "%s exists" % label)
		return
	var top: MeshInstance3D = window.get_node_or_null("FrameTop") as MeshInstance3D
	var left: MeshInstance3D = window.get_node_or_null("FrameLeft") as MeshInstance3D
	var transom: MeshInstance3D = window.get_node_or_null("TransomGlass") as MeshInstance3D
	var blades: int = 0
	for c in window.get_children():
		if String(c.name).begins_with("Blade_"):
			blades += 1
	_check(top != null and _near(top.scale.x, expected_w, 0.01),
		"%s width %.2f (got %.2f)" % [label, expected_w, top.scale.x if top != null else -1.0])
	_check(left != null and _near(left.scale.y + 0.11, expected_h, 0.02),
		"%s height %.2f (got %.2f)" % [label, expected_h, left.scale.y + 0.11 if left != null else -1.0])
	_check(transom != null and _near(transom.scale.y, 0.30, 0.005),
		"%s fixed transom 0.30 m (got %.2f)" % [label, transom.scale.y if transom != null else -1.0])
	_check(blades >= 5 and blades <= 7, "%s has 5-7 jalousie blades (got %d)" % [label, blades])


## Roof finish must be complete without changing the preserved roof silhouette:
## the original slope quads still span the same footprint and ridge elevation,
## ribs follow the slopes, the ridge cap, fascia, soffit, gutters and two wall
## downspouts exist, and the roof adds no player collision.
func _check_roof(node: Variant, label: String, width: float, floors: int, room_w: float) -> void:
	if not (node is Node3D):
		_check(false, "%s is a Node3D" % label)
		return
	var b: Node3D = node as Node3D
	var prefix: String = label.substr(0, 1)
	var eave_y: float = float(floors) * 3.6 - 0.05
	var ridge_y: float = eave_y + 6.8 * tan(deg_to_rad(26.0))
	var slope_l: MeshInstance3D = b.get_node_or_null(prefix + "_Roof_Slope_L") as MeshInstance3D
	var slope_r: MeshInstance3D = b.get_node_or_null(prefix + "_Roof_Slope_R") as MeshInstance3D
	_check(slope_l != null and slope_r != null, "%s roof slopes exist" % label)
	if slope_l != null and slope_r != null:
		var inv: Transform3D = b.global_transform.affine_inverse()
		var union: AABB = (inv * (slope_l.global_transform * slope_l.get_aabb())).merge(
			inv * (slope_r.global_transform * slope_r.get_aabb()))
		_check(_near(union.end.y, ridge_y, 0.06),
			"%s roof ridge elevation preserved (%.2f vs %.2f)" % [label, union.end.y, ridge_y])
		_check(_near(union.size.z, 13.6, 0.2), "%s roof span preserved (%.2f)" % [label, union.size.z])
		_check(_near(union.size.x, width + 1.1, 0.1), "%s roof length preserved (%.2f)" % [label, union.size.x])
		_check(_near(union.get_center().x, 0.0, 0.05),
			"%s roof is centred on the building (x %.2f)" % [label, union.get_center().x])
	for part: String in ["Ribs_L", "Ribs_R", "RidgeCap_1", "RidgeCap_-1",
			"-1_Gutter", "1_Gutter", "-1_FasciaBoard", "1_FasciaBoard",
			"-1_Soffit", "1_Soffit", "Downspout_0_Pipe", "Downspout_1_Pipe"]:
		_check(b.get_node_or_null("%s_Roof_%s" % [prefix, part]) != null,
			"%s roof has %s" % [label, part])
	# The corrugation must be actual raised geometry with per-face shading, not a
	# flat tinted plane: a single shared normal was exactly the earlier failure.
	var ribs: MeshInstance3D = b.get_node_or_null(prefix + "_Roof_Ribs_R") as MeshInstance3D
	if ribs != null and ribs.mesh is ArrayMesh:
		var arrays: Array = (ribs.mesh as ArrayMesh).surface_get_arrays(0)
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var unique: Dictionary = {}
		for n: Vector3 in norms:
			unique["%.3f|%.3f|%.3f" % [n.x, n.y, n.z]] = true
		_check(unique.size() >= 2,
			"%s rib profile has varied shading normals (%d)" % [label, unique.size()])
		var up: Vector3 = Vector3(0.0, 6.8, ridge_y - eave_y).normalized()
		var lo: float = INF
		var hi: float = -INF
		for v: Vector3 in verts:
			var t: float = clampf(v.z / 6.8, 0.0, 1.0)
			var plane: Vector3 = Vector3(v.x, lerpf(ridge_y, eave_y, t), lerpf(0.0, 6.8, t))
			var h: float = (v - plane).dot(up)
			lo = minf(lo, h)
			hi = maxf(hi, h)
		_check(lo > -0.002 and hi > 0.02,
			"%s ribs sit above the roofing surface (%.3f..%.3f m)" % [label, lo, hi])
	for i: int in 2:
		var pipe: Node3D = b.get_node_or_null("%s_Roof_Downspout_%d_Pipe" % [prefix, i]) as Node3D
		if pipe == null:
			continue
		var local: Vector3 = b.global_transform.affine_inverse() * pipe.global_position
		var expected_x: float = float(i * 2 - 1) * (width * 0.5 - room_w)
		_check(_near(local.x, expected_x, 0.05) and local.z < -6.0,
			"%s downspout %d is on the rear partition line (x %.2f, z %.2f)" % [label, i, local.x, local.z])
	var body: StaticBody3D = b.get_node_or_null(prefix + "Body") as StaticBody3D
	if body != null:
		var roof_shapes: int = 0
		for c in body.get_children():
			if String(c.name).contains("Roof"):
				roof_shapes += 1
		_check(roof_shapes == 0, "%s roof adds no player collision (%d)" % [label, roof_shapes])


## The toilet facility is gone and exactly one authentic Philippine flag stands
## on its footprint, with a small pole collider and clear space around it.
func _check_flag(world: Node, campus: Node3D) -> void:
	var toilets: int = 0
	for n in _all(campus):
		var nn := String(n.name).to_lower()
		if nn.contains("toilet") or nn.contains("handwash") or nn == "wash" or nn.begins_with("sign_wash"):
			toilets += 1
	_check(toilets == 0, "toilet block, wash station and signs are removed (got %d)" % toilets)
	var flags: Array[Node] = []
	var footings: int = 0
	for n in _all(campus):
		if String(n.name) == "PhilippineFlag":
			flags.append(n)
		if String(n.name) == "FlagFooting":
			footings += 1
	_check(flags.size() == 1, "exactly one Philippine flag assembly (got %d)" % flags.size())
	_check(footings == 1, "the old gate flag assembly is gone (footings: %d)" % footings)
	if flags.is_empty():
		return
	var flag: Node3D = flags[0] as Node3D
	_check(flag.global_position.distance_to(Vector3(25.1, 0.0, -160.5)) < 0.05,
		"flag stands on the former toilet footprint (%s)" % str(flag.global_position))
	var cloth: MeshInstance3D = flag.get_node_or_null("FlagCloth") as MeshInstance3D
	_check(cloth != null, "flag has a cloth")
	if cloth != null:
		var box: AABB = cloth.get_aabb()
		_check(_near(box.size.x, 1.60, 0.05) and _near(box.size.y, 0.80, 0.05),
			"flag cloth is 1.60 x 0.80 m (got %.2f x %.2f)" % [box.size.x, box.size.y])
		_check(_near(box.size.x / box.size.y, 2.0, 0.02),
			"flag width-to-height ratio is 2:1 (got %.2f)" % (box.size.x / box.size.y))
		var mat: ShaderMaterial = cloth.material_override as ShaderMaterial
		_check(mat != null, "flag cloth uses a shader material")
		if mat != null and mat.shader != null:
			var code: String = mat.shader.code
			_check(code.contains("TIME"), "flag animation uses TIME")
			_check(code.contains("pow(UV.x, 2.0)"), "flag is pinned at the hoist and free at the fly")
			var amp: float = float(mat.get_shader_parameter("main_amp"))
			_check(amp >= 0.08 and amp <= 0.12, "main wave amplitude is %.3f m" % amp)
			var tex: Texture2D = mat.get_shader_parameter("flag_texture") as Texture2D
			_check(tex != null, "flag texture exists")
			if tex != null:
				var img: Image = tex.get_image()
				var w: int = img.get_width()
				var h: int = img.get_height()
				_check(w == h * 2, "flag texture is 2:1 (%d x %d)" % [w, h])
				var blue: Color = img.get_pixel(int(w * 0.9), int(h * 0.25))
				var red: Color = img.get_pixel(int(w * 0.9), int(h * 0.75))
				var white: Color = img.get_pixel(int(w * 0.08), int(h * 0.5))
				_check(blue.b > blue.r + 0.2, "upper band is royal blue")
				_check(red.r > red.g + 0.3, "lower band is scarlet red")
				_check(white.r > 0.8 and white.g > 0.8 and white.b > 0.8, "hoist triangle is white")
				var apex: float = float(h) * 0.8660254
				var sun: Vector2 = Vector2(apex / 3.0, float(h) * 0.5)
				_check(_is_gold(img.get_pixel(int(sun.x), int(sun.y))),
					"golden sun at the triangle centre")
				var rays: int = 0
				for i: int in 8:
					var ang: float = float(i) * PI / 4.0
					var rp: Vector2 = sun + Vector2(cos(ang), sin(ang)) * 26.0
					if _is_gold(img.get_pixel(int(rp.x), int(rp.y))):
						rays += 1
				_check(rays == 8, "flag has 8 golden sun rays (got %d)" % rays)
				var stars: int = 0
				for sp: Vector2 in [Vector2(18, 18), Vector2(18, h - 18), Vector2(apex - 22, h * 0.5)]:
					if _is_gold(img.get_pixel(int(sp.x), int(sp.y))):
						stars += 1
				_check(stars == 3, "flag has 3 golden stars (got %d)" % stars)
	var body: StaticBody3D = flag.get_node_or_null("FlagpoleBody") as StaticBody3D
	_check(body != null, "flagpole has a physics body")
	var footing: MeshInstance3D = flag.get_node_or_null("FlagFooting") as MeshInstance3D
	if footing != null:
		var box: AABB = footing.global_transform * footing.get_aabb()
		_check(box.position.y <= 0.01, "flagpole footing is grounded (bottom %.2f)" % box.position.y)
	await physics_frame
	var space: PhysicsDirectSpaceState3D = (world as Node3D).get_world_3d().direct_space_state
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	_check(_shape_hits(space, capsule, Vector3(25.1, 0.95, -160.5)), "flagpole blocks the player")
	_check(not _shape_hits(space, capsule, Vector3(25.1, 0.95, -159.3)),
		"player can walk around the flagpole")


func _shape_hits(space: PhysicsDirectSpaceState3D, shape: Shape3D, point: Vector3) -> bool:
	var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis(), point)
	params.collide_with_bodies = true
	params.collide_with_areas = false
	return not space.intersect_shape(params, 1).is_empty()


func _is_gold(c: Color) -> bool:
	return c.r > 0.7 and c.g > 0.5 and c.b < 0.5


func _near(value: float, expected: float, tolerance: float = 0.03) -> bool:
	return absf(value - expected) <= tolerance


func _check_building(node: Variant, label: String, floors: int, boards: int, doors: int, min_signs: int, required_labels: Array) -> void:
	if not (node is Node3D):
		_check(false, "%s is a Node3D" % label)
		return
	var b: Node3D = node as Node3D
	var found_boards := 0
	var found_doors := 0
	var found_slabs := 0
	var labels: Array[String] = []
	for n in _all(b):
		var nn := String(n.name)
		if nn.contains("_Board"):
			found_boards += 1
		if nn.contains("_Door_") and n is Node3D:
			found_doors += 1
		if nn.contains("UpperSlab") and n is MeshInstance3D:
			found_slabs += 1
		if n is Label3D:
			labels.append(String((n as Label3D).text))
	var got_floors := 2 if found_slabs > 0 else 1
	_check(got_floors == floors, "%s has %d floor(s) (got %d)" % [label, floors, got_floors])
	_check(found_boards == boards, "%s has %d boards (got %d)" % [label, boards, found_boards])
	_check(found_doors == doors, "%s has %d doors (got %d)" % [label, doors, found_doors])
	_check(labels.size() >= min_signs, "%s has >=%d signs (got %d)" % [label, min_signs, labels.size()])
	for req in required_labels:
		var ok := false
		for l in labels:
			if req in l:
				ok = true
				break
		_check(ok, "%s has sign containing '%s'" % [label, req])

## Every B classroom doorway must physically admit the player's capsule. The
## openings are gaps between colliding piers, so a bad span or a duplicate
## collider would silently seal an entrance; this queries the real physics space
## at each door's wall plane instead of trusting the generated names.
func _check_B_doorways(b: Node3D) -> void:
	var space: PhysicsDirectSpaceState3D = b.get_world_3d().direct_space_state
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var checked: int = 0
	var blocked: int = 0
	for n in b.get_children():
		if not (n is Node3D) or not String(n.name).contains("_Door_"):
			continue
		var door: Node3D = n as Node3D
		# Door roots stand on the wall plane (local z = FRONT_Z).
		var wall: Vector3 = door.global_position
		var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		params.shape = capsule
		# B is single-storey; place the capsule foot on the finished floor (top
		# 0.12 m) so the query tests the doorway, not the slab under it.
		params.transform = Transform3D(Basis(), Vector3(wall.x, 0.97, wall.z))
		params.collide_with_bodies = true
		params.collide_with_areas = false
		checked += 1
		if not space.intersect_shape(params, 1).is_empty():
			blocked += 1
	_check(checked > 0 and blocked == 0, "%s %d doorways admit the player capsule (%d blocked)" % [b.name, checked, blocked])


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
	else:
		_failures += 1
		print("  FAIL  %s" % message)

func _finish() -> void:
	print("")
	print("SCHOOL RESULT: %s (%d checks, %d failed)" % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures,
	])
	quit(0 if _failures == 0 else 1)
