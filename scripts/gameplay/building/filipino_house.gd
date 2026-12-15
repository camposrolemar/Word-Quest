class_name FilipinoHouse
extends RefCounted
## Procedural low-poly builder for the HOME / Day 1 family residence.
##
## Replaces the medieval-style 4 x 4 m kit cottage with a recognisable rural Filipino
## provincial house: a rectangular cream-plastered single-storey volume, a wide galvanized
## iron gable roof whose ridge runs east-west (so the road-facing side shows a long roof
## slope over a covered veranda, not a triangular cabin front), jalousie windows, a timber
## veranda with steps, bamboo wall accents and a lived-in household yard.
##
## All geometry here is built in-engine from boxes, cylinders and SurfaceTool sheets. No new
## imported assets are required: decorative plants reuse ModelLibrary.NATURE where a kit
## model already exists. The caller (VillageWorld._setup_cottage) owns the StaticBody3D that
## receives the colliders and keeps the authored HOME signpost / marker anchor untouched.
##
## Every size is in world metres at the village's 1 m = 1 unit scale.

# --- shared palette -----------------------------------------------------------

static var _palette: Dictionary = {}

static func palette() -> Dictionary:
	if _palette.is_empty():
		_palette = {
			"plaster": _mat(Color(0.865, 0.805, 0.665)),
			"plaster_alt": _mat(Color(0.825, 0.755, 0.605), 0.88, 0.0, true),
			"wood": _mat(Color(0.475, 0.305, 0.160)),
			"wood_dark": _mat(Color(0.285, 0.165, 0.080)),
			"bamboo": _mat(Color(0.680, 0.525, 0.300)),
			"bamboo_dark": _mat(Color(0.565, 0.410, 0.215)),
			"concrete": _mat(Color(0.690, 0.670, 0.615)),
			"roof": _mat(Color(0.575, 0.590, 0.565), 0.72, 0.25, true),
			"roof_underside": _mat(Color(0.385, 0.415, 0.410), 0.88, 0.05, true),
			"ridge": _mat(Color(0.430, 0.455, 0.455), 0.70, 0.20),
			"glass": _mat(Color(0.120, 0.180, 0.220), 0.25, 0.30, true),
			"curtain": _mat(Color(0.900, 0.850, 0.710)),
			"leaf": _mat(Color(0.205, 0.440, 0.185), 0.88, 0.0, true),
			"leaf_light": _mat(Color(0.325, 0.555, 0.225), 0.88, 0.0, true),
			"soil": _mat(Color(0.340, 0.250, 0.165)),
			"drum": _mat(Color(0.165, 0.305, 0.425), 0.55, 0.10),
			"stone": _mat(Color(0.560, 0.550, 0.500)),
			"path": _mat(Color(0.535, 0.470, 0.365)),
			"cloth_white": _mat(Color(0.94, 0.92, 0.87), 0.90, 0.0, true),
			"cloth_sky": _mat(Color(0.55, 0.72, 0.85), 0.90, 0.0, true),
			"cloth_blue": _mat(Color(0.35, 0.52, 0.72), 0.90, 0.0, true),
			"cloth_pink": _mat(Color(0.88, 0.62, 0.64), 0.90, 0.0, true),
			"cloth_red": _mat(Color(0.72, 0.38, 0.34), 0.90, 0.0, true),
			"cloth_yellow": _mat(Color(0.90, 0.78, 0.45), 0.90, 0.0, true),
			"cloth_lav": _mat(Color(0.68, 0.62, 0.82), 0.90, 0.0, true),
			"cloth_green": _mat(Color(0.58, 0.74, 0.55), 0.90, 0.0, true),
			"doormat": _mat(Color(0.350, 0.250, 0.165)),
			"flower_red": _mat(Color(0.760, 0.315, 0.270)),
			"flower_yellow": _mat(Color(0.900, 0.720, 0.270)),
			"wood_warm": _mat(Color(0.560, 0.385, 0.220)),
			"wood_table": _mat(Color(0.500, 0.340, 0.195)),
			"fabric_beige": _mat(Color(0.820, 0.760, 0.640)),
			"fabric_green": _mat(Color(0.420, 0.520, 0.360)),
			"fabric_rust": _mat(Color(0.680, 0.420, 0.300)),
			"rug_warm": _mat(Color(0.720, 0.560, 0.380)),
			"rug_pattern": _mat(Color(0.580, 0.420, 0.280)),
			"screen": _mat(Color(0.08, 0.09, 0.11), 0.25, 0.0),
			"tv_frame": _mat(Color(0.12, 0.12, 0.13), 0.40, 0.0),
			"ceramic": _mat(Color(0.92, 0.90, 0.85)),
			"metal": _mat(Color(0.55, 0.55, 0.52), 0.35, 0.55),
			"book_red": _mat(Color(0.62, 0.22, 0.20)),
			"book_blue": _mat(Color(0.22, 0.34, 0.52)),
			"book_green": _mat(Color(0.28, 0.44, 0.28)),
			"clock_white": _mat(Color(0.94, 0.92, 0.88)),
		}
	return _palette


static func _mat(
	colour: Color, roughness: float = 0.88, metallic: float = 0.0,
	two_sided: bool = false
) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	if metallic > 0.0:
		material.metallic = metallic
	else:
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if two_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


# --- primitives ---------------------------------------------------------------

static func _box(
	parent: Node3D, node_name: String, centre: Vector3, size: Vector3,
	material: BaseMaterial3D, body: StaticBody3D = null, yaw: float = 0.0
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	instance.rotation.y = yaw
	parent.add_child(instance)
	if body != null:
		# The AABB's centre is zero, so local_box() puts the collider exactly on the mesh;
		# its size must be the box mesh's real size, not a fixed unit cube.
		WorldBuildingKit.local_box(body, instance, AABB(-size * 0.5, size))
	return instance


static func _cylinder(
	parent: Node3D, node_name: String, centre: Vector3,
	bottom_radius: float, top_radius: float, height: float,
	material: BaseMaterial3D, segments: int = 8, body: StaticBody3D = null
) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = bottom_radius
	mesh.top_radius = top_radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	parent.add_child(instance)
	if body != null:
		WorldBuildingKit.local_box(
			body, instance,
			AABB(Vector3(-bottom_radius, -height * 0.5, -bottom_radius),
				Vector3(bottom_radius * 2.0, height, bottom_radius * 2.0))
		)
	return instance


## A corrugated iron sheet running along x, sloping between two z rows.
## `z_from` must be the lower z row and `z_to` the higher one; `y_from`/`y_to` are the sheet's
## heights at those rows. The winding below faces up and outward on both roof slopes, so no
## cull or normal-flip trick is needed. Corrugation runs down the slope (ribbing across x),
## as it does on a real galvanized iron roof.
static func _corrugated_sheet(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z_from: float, z_to: float,
	y_from: float, y_to: float, material: BaseMaterial3D,
	rib_pitch: float = 0.28, rib_height: float = 0.035
) -> MeshInstance3D:
	var span: float = x1 - x0
	var columns: int = clampi(int(ceil(span / rib_pitch) * 4), 8, 220)
	# Vertices are authored about the sheet's own centre, not at world coordinates: the node's
	# origin then sits at the house, which keeps culling, batching and layout probes honest.
	var centre: Vector3 = Vector3(
		(x0 + x1) * 0.5, (y_from + y_to) * 0.5, (z_from + z_to) * 0.5
	)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs: PackedFloat32Array = PackedFloat32Array()
	for index: int in columns + 1:
		xs.append(x0 + span * float(index) / float(columns))
	for index: int in columns:
		var xa: float = xs[index]
		var xb: float = xs[index + 1]
		var ya_from: float = y_from + sin(TAU * xa / rib_pitch) * rib_height
		var yb_from: float = y_from + sin(TAU * xb / rib_pitch) * rib_height
		var ya_to: float = y_to + sin(TAU * xa / rib_pitch) * rib_height
		var yb_to: float = y_to + sin(TAU * xb / rib_pitch) * rib_height
		var a: Vector3 = Vector3(xa, ya_from, z_from) - centre
		var b: Vector3 = Vector3(xb, yb_from, z_from) - centre
		var c: Vector3 = Vector3(xa, ya_to, z_to) - centre
		var d: Vector3 = Vector3(xb, yb_to, z_to) - centre
		tool.set_uv(Vector2(xa, z_from) * 0.25)
		tool.add_vertex(a)
		tool.set_uv(Vector2(xa, z_to) * 0.25)
		tool.add_vertex(c)
		tool.set_uv(Vector2(xb, z_from) * 0.25)
		tool.add_vertex(b)
		tool.set_uv(Vector2(xb, z_from) * 0.25)
		tool.add_vertex(b)
		tool.set_uv(Vector2(xa, z_to) * 0.25)
		tool.add_vertex(c)
		tool.set_uv(Vector2(xb, z_to) * 0.25)
		tool.add_vertex(d)
	tool.index()
	tool.generate_normals()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = tool.commit()
	instance.material_override = material
	instance.position = centre
	parent.add_child(instance)
	return instance


## A triangular plaster panel in the plane x = const: the gable face at a side wall.
static func _gable_x(
	parent: Node3D, node_name: String, x: float,
	z0: float, z1: float, base_y: float, ridge_z: float, ridge_y: float,
	material: BaseMaterial3D
) -> MeshInstance3D:
	var centre: Vector3 = Vector3(x, (base_y + ridge_y) * 0.5, (z0 + z1) * 0.5)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in [
		Vector3(x, base_y, z0),
		Vector3(x, base_y, z1),
		Vector3(x, ridge_y, ridge_z),
	]:
		tool.set_uv(Vector2(point.z, point.y) * 0.3)
		tool.add_vertex(point - centre)
	tool.index()
	tool.generate_normals()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = tool.commit()
	instance.material_override = material
	instance.position = centre
	parent.add_child(instance)
	return instance


## A board lying along a sloped z edge of a gable, rotated about x.
static func _slope_board_x(
	parent: Node3D, node_name: String, centre: Vector3,
	length: float, thickness: float, depth: float, pitch: float,
	material: BaseMaterial3D
) -> MeshInstance3D:
	var instance: MeshInstance3D = _box(
		parent, node_name, centre, Vector3(depth, thickness, length), material
	)
	instance.rotation.x = pitch
	return instance


# --- the house ----------------------------------------------------------------

## Builds the whole HOME residence under `root`, putting every solid collider on `body`.
## `door_x` is the world x of the doorway axis, kept equal to the village's DOOR_CELL.x so the
## HOME marker and the veranda steps stay on the same line.
static func build(root: Node3D, body: StaticBody3D, centre: Vector3, door_x: float) -> void:
	var p: Dictionary = palette()
	var x0: float = centre.x - 4.0
	var x1: float = centre.x + 4.0
	var z0: float = centre.z - 3.0
	var z1: float = centre.z + 3.0
	var door_cx: float = centre.x + door_x
	var base_y: float = 0.20
	var wall_top: float = 3.05
	var ridge_y: float = 4.85
	var ridge_z: float = centre.z
	var eave_y: float = 3.05
	var north_eave_z: float = z0 - 0.70
	var south_eave_z: float = z1 + 0.70
	var roof_x0: float = x0 - 0.70
	var roof_x1: float = x1 + 0.70

	_build_foundation(root, body, centre, base_y, p)
	_build_walls(root, body, centre, x0, x1, z0, z1, door_cx, base_y, wall_top, p)
	_build_roof(
		root, centre, z0, z1, roof_x0, roof_x1,
		north_eave_z, south_eave_z, ridge_z, ridge_y, eave_y, p
	)
	_build_veranda(root, body, centre, z0, z1, door_cx, p)
	_build_openings(root, body, centre, door_cx, z0, z1, base_y, wall_top, p)
	_build_bamboo(root, centre, base_y, door_cx, p)
	_build_yard(root, body, centre, door_cx, x0, x1, z0, z1, p)
	_build_interior(root, body, centre, x0, x1, z0, z1, door_cx, base_y, p)
	# Interior camera zone over the house body (veranda excluded: it keeps the outdoor
	# profile). Small-room tuning: closer arm and a lower pitch ceiling under this roof.
	var zone: CameraInteriorZone = CameraInteriorZone.add_zone(
		root, "HomeInteriorZone",
		centre + Vector3(0.0, 1.7, 0.0),
		Vector3(8.4, 3.4, 6.4)
	)
	zone.indoor_distance = 3.0
	zone.indoor_pitch_degrees = 20.0
	zone.indoor_max_pitch_degrees = 34.0
	zone.indoor_look_height = 0.9


static func _build_foundation(
	root: Node3D, body: StaticBody3D, centre: Vector3,
	base_y: float, p: Dictionary
) -> void:
	# A slightly raised light-concrete slab. Low enough (0.20 m) that the learner can step from
	# the yard onto the veranda without a jump.
	_box(
		root, "HomeFoundation", centre + Vector3(0.0, base_y * 0.5, 0.0),
		Vector3(8.60, base_y, 6.60), p["concrete"], body
	)
	# A darker footing course reads as a separate concrete foundation under the plaster.
	for side: float in [-1.0, 1.0]:
		_box(
			root, "HomeFootingX%s" % ("W" if side < 0.0 else "E"),
			centre + Vector3(side * 4.14, 0.055, 0.0),
			Vector3(0.18, 0.11, 6.60), p["stone"], body
		)
		_box(
			root, "HomeFootingZ%s" % ("N" if side < 0.0 else "S"),
			centre + Vector3(0.0, 0.055, side * 3.14),
			Vector3(8.60, 0.11, 0.18), p["stone"], body
		)


static func _build_walls(
	root: Node3D, body: StaticBody3D, centre: Vector3,
	x0: float, x1: float, z0: float, z1: float,
	door_cx: float, base_y: float, wall_top: float, p: Dictionary
) -> void:
	var height: float = wall_top - base_y
	var cy: float = (wall_top + base_y) * 0.5
	var thickness: float = 0.24
	# Front (south, road-facing) wall: solid bays plus separate sills and headers over the
	# doorway and the two window openings, so the openings are real holes rather than decals.
	var door_half: float = 0.60
	var win_a: Vector2 = Vector2(centre.x - 3.45, centre.x - 1.95)
	var win_b: Vector2 = Vector2(centre.x + 0.65, centre.x + 2.15)
	var openings: Array[Vector2] = [
		Vector2(door_cx - door_half, door_cx + door_half),
		win_a, win_b,
	]
	# The solid bays are generated by walking the gaps in ascending x. The door is declared
	# first for readability, but it is not the westernmost opening: without this sort the
	# builder emits one solid slab from the west window's east edge to the east window's west
	# edge, which silently fills the doorway with an invisible wall.
	openings.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor: float = x0
	for opening: Vector2 in openings:
		if opening.x - cursor > 0.01:
			_box(
				root, "FrontWallSolid", Vector3((cursor + opening.x) * 0.5, cy, z1),
				Vector3(opening.x - cursor, height, thickness), p["plaster"], body
			)
		cursor = opening.y
	if x1 - cursor > 0.01:
		_box(
			root, "FrontWallSolid", Vector3((cursor + x1) * 0.5, cy, z1),
			Vector3(x1 - cursor, height, thickness), p["plaster"], body
		)
	# Door header leaves a 2.15 m high opening; window sills/headers leave 1.30 m of glass.
	_box(
		root, "FrontDoorHeader", Vector3(door_cx, (2.35 + wall_top) * 0.5, z1),
		Vector3(door_half * 2.0, wall_top - 2.35, thickness), p["plaster"], body
	)
	for win: Vector2 in [win_a, win_b]:
		_box(
			root, "FrontWindowSill", Vector3((win.x + win.y) * 0.5, (base_y + 1.15) * 0.5, z1),
			Vector3(win.y - win.x, 1.15 - base_y, thickness), p["plaster"], body
		)
		_box(
			root, "FrontWindowHeader", Vector3((win.x + win.y) * 0.5, (2.45 + wall_top) * 0.5, z1),
			Vector3(win.y - win.x, wall_top - 2.45, thickness), p["plaster"], body
		)
	# Back wall with a real jalousie opening: 1.20 m wide (centred on the house),
	# sill y = 1.15, header y = 2.45 — the same opening height as the front windows.
	# Below/above bands and side piers keep the wall solid around it; the jalousie
	# assembly itself is built in _build_openings.
	var rear_win_half: float = 0.60
	_box(
		root, "BackWallBelow", Vector3(centre.x, (base_y + 1.15) * 0.5, z0),
		Vector3(x1 - x0, 1.15 - base_y, thickness), p["plaster"], body
	)
	_box(
		root, "BackWallAbove", Vector3(centre.x, (2.45 + wall_top) * 0.5, z0),
		Vector3(x1 - x0, wall_top - 2.45, thickness), p["plaster"], body
	)
	_box(
		root, "BackWallPierW",
		Vector3((x0 + centre.x - rear_win_half) * 0.5, (1.15 + 2.45) * 0.5, z0),
		Vector3(centre.x - rear_win_half - x0, 1.30, thickness), p["plaster"], body
	)
	_box(
		root, "BackWallPierE",
		Vector3((centre.x + rear_win_half + x1) * 0.5, (1.15 + 2.45) * 0.5, z0),
		Vector3(x1 - centre.x - rear_win_half, 1.30, thickness), p["plaster"], body
	)
	# Side walls. The east wall carries a small vent window; both get bamboo accents later.
	for side: float in [-1.0, 1.0]:
		var wx: float = centre.x + side * 4.0
		_box(
			root, "SideWall", Vector3(wx, cy, centre.z),
			Vector3(thickness, height, z1 - z0), p["plaster"], body
		)
	# Timber corner pilasters and a painted band at the wall head.
	for cx: float in [x0, x1]:
		for cz: float in [z0, z1]:
			_box(
				root, "CornerPost", Vector3(cx, cy, cz),
				Vector3(0.22, height, 0.22), p["wood"], body
			)
	_box(
		root, "WallHeadBandSouth", Vector3(centre.x, wall_top - 0.09, z1 + 0.02),
		Vector3(x1 - x0, 0.14, 0.10), p["wood"]
	)
	_box(
		root, "WallHeadBandNorth", Vector3(centre.x, wall_top - 0.09, z0 - 0.02),
		Vector3(x1 - x0, 0.14, 0.10), p["wood"]
	)


## Registers a corrugated sheet as a camera occluder (camera-only layer; the sheet stays
## visual-only for the player, exactly as authored). The collider is the sheet's four
## corners, thickened ±0.03 m along its normal, in the instance's own centred space.
static func _register_sheet_occluder(
	instance: MeshInstance3D,
	x0: float, x1: float, z_from: float, z_to: float, y_from: float, y_to: float
) -> void:
	if instance == null:
		return
	var c: Vector3 = instance.position
	var a: Vector3 = Vector3(x0, y_from, z_from) - c
	var b: Vector3 = Vector3(x1, y_from, z_from) - c
	var cc: Vector3 = Vector3(x0, y_to, z_to) - c
	var d: Vector3 = Vector3(x1, y_to, z_to) - c
	var n: Vector3 = (b - a).cross(cc - a).normalized()
	if n.length_squared() < 0.001:
		return
	var pts: PackedVector3Array = PackedVector3Array()
	for pnt: Vector3 in [a, b, cc, d]:
		pts.append(pnt + n * 0.03)
		pts.append(pnt - n * 0.03)
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = pts
	FollowCamera3D.register_occluder(
		instance.get_parent(), instance, shape,
		Transform3D(Basis.IDENTITY, instance.position)
	)


static func _build_roof(
	root: Node3D, centre: Vector3, z0: float, z1: float,
	roof_x0: float, roof_x1: float, north_eave_z: float, south_eave_z: float,
	ridge_z: float, ridge_y: float, eave_y: float, p: Dictionary
) -> void:
	# The ridge runs east-west: from the road the learner sees a long galvanized slope over
	# the veranda, not the triangular gable that made the old cottage look like an A-frame.
	_register_sheet_occluder(
		_corrugated_sheet(
			root, "RoofNorthSlope", roof_x0, roof_x1, north_eave_z, ridge_z,
			eave_y, ridge_y, p["roof"]
		),
		roof_x0, roof_x1, north_eave_z, ridge_z, eave_y, ridge_y
	)
	_register_sheet_occluder(
		_corrugated_sheet(
			root, "RoofSouthSlope", roof_x0, roof_x1, ridge_z, south_eave_z,
			ridge_y, eave_y, p["roof"]
		),
		roof_x0, roof_x1, ridge_z, south_eave_z, ridge_y, eave_y
	)
	# Ridge cap, eave fascia and close-fitting barge boards give the sheet real edges.
	_box(
		root, "RoofRidgeCap", Vector3(centre.x, ridge_y + 0.06, ridge_z),
		Vector3(roof_x1 - roof_x0 + 0.06, 0.17, 0.52), p["ridge"]
	)
	for eave_z: float in [north_eave_z, south_eave_z]:
		_box(
			root, "RoofFascia", Vector3(centre.x, eave_y - 0.04, eave_z),
			Vector3(roof_x1 - roof_x0 + 0.04, 0.18, 0.14), p["wood_dark"]
		)
	# Gable faces at the two side walls, filled down to the wall head. The base used to
	# sit 0.25 m above the wall top (3.30 vs 3.05) with only the tie beam in between,
	# leaving an open slot under each gable; and the triangle's single-sided plaster
	# material was culled from the west, so the west gable vanished entirely from
	# outside, exposing the roof framing and interior.
	var gable_base: float = wall_top_y()
	for side: float in [-1.0, 1.0]:
		var gx: float = centre.x + side * 4.0
		var gable_mesh: MeshInstance3D = _gable_x(
			root, "HomeGable", gx, z0, z1, gable_base, ridge_z, ridge_y, p["plaster_alt"]
		)
		# Camera occluder: the gable triangle above the wall head, thickened in x.
		var gc: Vector3 = gable_mesh.position
		var gpts: PackedVector3Array = PackedVector3Array()
		for gp: Vector3 in [
			Vector3(gx, gable_base, z0) - gc,
			Vector3(gx, gable_base, z1) - gc,
			Vector3(gx, ridge_y, ridge_z) - gc,
		]:
			gpts.append(gp + Vector3(0.03, 0.0, 0.0))
			gpts.append(gp - Vector3(0.03, 0.0, 0.0))
		var gshape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		gshape.points = gpts
		FollowCamera3D.register_occluder(
			root, gable_mesh, gshape, Transform3D(Basis.IDENTITY, gable_mesh.position)
		)
		_box(
			root, "HomeGableTie", Vector3(gx, wall_top_y() + 0.09, centre.z),
			Vector3(0.12, 0.18, z1 - z0), p["wood_dark"]
		)
		var rise: float = ridge_y - gable_base
		var half_run: float = (z1 - z0) * 0.5
		var slope: float = sqrt(half_run * half_run + rise * rise)
		var pitch: float = atan2(rise, half_run)
		_slope_board_x(
			root, "HomeBargeNorth", Vector3(gx, (gable_base + ridge_y) * 0.5,
				centre.z - half_run * 0.5),
			slope, 0.14, 0.10, -pitch, p["wood_dark"]
		)
		_slope_board_x(
			root, "HomeBargeSouth", Vector3(gx, (gable_base + ridge_y) * 0.5,
				centre.z + half_run * 0.5),
			slope, 0.14, 0.10, pitch, p["wood_dark"]
		)
	# Corrugated roof sheets are intentionally visual-only: the walls below carry collision,
	# so the learner can never clip through a wall by jumping into the eave.


static func wall_top_y() -> float:
	return 3.05


static func _build_veranda(
	root: Node3D, body: StaticBody3D, centre: Vector3,
	_z0: float, z1: float, door_cx: float, p: Dictionary
) -> void:
	var porch_z: float = z1 + 1.60
	var porch_front: float = z1 + 3.20
	# Timber deck, a shade darker than the floor inside.
	_box(
		root, "VerandaDeck", Vector3(centre.x, 0.16, porch_z),
		Vector3(6.60, 0.12, 3.20), p["wood"], body
	)
	for index: int in 7:
		_box(
			root, "VerandaPlankSeam",
			Vector3(centre.x - 2.85 + float(index) * 0.95, 0.224, porch_z),
			Vector3(0.025, 0.006, 3.18), p["wood_dark"]
		)
	# Lean-to canopy: a second galvanized sheet carried by the veranda posts. A slightly lower,
	# darker sheet inside it is the shaded underside seen from the yard; two flat surfaces, no
	# shadow map, so the GL Compatibility renderer pays nothing extra for the depth cue.
	_register_sheet_occluder(
		_corrugated_sheet(
			root, "VerandaCanopy", centre.x - 3.40, centre.x + 3.40,
			z1 + 0.10, porch_front + 0.10, 3.00, 2.74, p["roof"], 0.28, 0.03
		),
		centre.x - 3.40, centre.x + 3.40, z1 + 0.10, porch_front + 0.10, 3.00, 2.74
	)
	_register_sheet_occluder(
		_corrugated_sheet(
			root, "VerandaCanopyUnderside", centre.x - 3.38, centre.x + 3.38,
			z1 + 0.12, porch_front + 0.08, 2.96, 2.70, p["roof_underside"], 0.28, 0.03
		),
		centre.x - 3.38, centre.x + 3.38, z1 + 0.12, porch_front + 0.08, 2.96, 2.70
	)
	_box(
		root, "VerandaFascia", Vector3(centre.x, 2.70, porch_front + 0.12),
		Vector3(6.90, 0.16, 0.13), p["wood_dark"]
	)
	# Three front posts, two back posts tied to the house wall.
	for px: float in [centre.x - 3.05, centre.x, centre.x + 3.05]:
		_box(
			root, "VerandaPost", Vector3(px, 1.48, porch_front - 0.10),
			Vector3(0.16, 2.56, 0.16), p["wood_dark"], body
		)
	for px: float in [centre.x - 3.05, centre.x + 3.05]:
		_box(
			root, "VerandaBackPost", Vector3(px, 1.48, z1 + 0.16),
			Vector3(0.16, 2.56, 0.16), p["wood_dark"], body
		)
	# Front railing, split around the steps on the door axis.
	for span: Vector2 in [
		Vector2(centre.x - 3.20, door_cx - 0.86),
		Vector2(door_cx + 0.86, centre.x + 3.20),
	]:
		for rail_y: float in [0.74, 1.16]:
			_box(
				root, "VerandaRail",
				Vector3((span.x + span.y) * 0.5, rail_y, porch_front - 0.06),
				Vector3(span.y - span.x, 0.075, 0.075), p["wood"]
			)
		var count: int = maxi(1, int(round((span.y - span.x) / 0.70)))
		for index: int in count + 1:
			var bx: float = span.x + (span.y - span.x) * float(index) / float(count)
			_box(
				root, "VerandaBaluster", Vector3(bx, 0.70, porch_front - 0.06),
				Vector3(0.07, 1.00, 0.07), p["wood"]
			)
	# Side rails, so the deck still reads as a veranda from a three-quarter view.
	for side: float in [-1.0, 1.0]:
		_box(
			root, "VerandaSideRail",
			Vector3(centre.x + side * 3.22, 1.02, porch_z),
			Vector3(0.075, 0.075, 3.10), p["wood"]
		)
	# Two shallow visual risers. They carry no collider: a CharacterBody3D cannot climb a box's
	# vertical face, so the walkable surface is a hidden shallow ramp running through them.
	_box(
		root, "HomeStep", Vector3(door_cx, 0.055, porch_front + 0.28),
		Vector3(1.65, 0.11, 0.55), p["concrete"]
	)
	_box(
		root, "HomeLanding", Vector3(door_cx, 0.022, porch_front + 0.62),
		Vector3(1.85, 0.045, 0.28), p["stone"]
	)
	var ramp_size: Vector3 = Vector3(1.80, 0.05, 2.40)
	var ramp: MeshInstance3D = _box(
		root, "HomeStepRamp", Vector3(door_cx, 0.087, porch_front + 0.40),
		ramp_size, p["wood"]
	)
	# The low end sinks below the meadow so its edge cannot be felt; the high end meets the
	# deck top at 0.22 m. Gentle enough to stay inside the avatar's 45-degree floor limit.
	ramp.rotation.x = atan2(0.28, 2.40)
	ramp.visible = false
	# Added after the rotation: local_box copies the instance transform into the collider.
	WorldBuildingKit.local_box(body, ramp, AABB(-ramp_size * 0.5, ramp_size))
	# A small wooden bench under the east end of the canopy.
	_box(
		root, "VerandaBenchSeat", Vector3(centre.x + 2.05, 0.66, porch_z - 0.55),
		Vector3(1.45, 0.08, 0.42), p["wood"]
	)
	_box(
		root, "VerandaBenchBack", Vector3(centre.x + 2.05, 1.02, porch_z - 0.75),
		Vector3(1.45, 0.62, 0.07), p["wood"]
	)
	for side: float in [-1.0, 1.0]:
		_box(
			root, "VerandaBenchLeg",
			Vector3(centre.x + 2.05 + side * 0.60, 0.44, porch_z - 0.55),
			Vector3(0.09, 0.44, 0.38), p["wood_dark"]
		)
	# Two potted ornamentals on the deck.
	_potted_plant(root, Vector3(centre.x - 2.55, 0.28, porch_front - 0.60), 0.85, p)
	_potted_plant(root, Vector3(centre.x + 2.85, 0.28, z1 + 0.55), 0.75, p)


static func _build_openings(
	root: Node3D, body: StaticBody3D, centre: Vector3,
	door_cx: float, z0: float, z1: float, base_y: float, wall_top: float, p: Dictionary
) -> void:
	# Front door: a real timber leaf on a hinge pivot at the EAST jamb, placed at the
	# leaf's outer corner (wall face + one leaf thickness, like a butt-hinge knuckle).
	# Positive Y rotation swings the leaf outward (+Z, toward the veranda/yard) and on
	# to a full 180 degrees, where it rests flat against the blank wall segment east
	# of the doorway — clear of the west window a west hinge would cover. The leaf
	# carries no collider, so the measured doorway stays walkable. Starts CLOSED;
	# village_world drives the automatic proximity open/close animation.
	var door_leaf_width: float = 1.04
	var door_leaf_height: float = 2.0
	var door_leaf_thick: float = 0.075
	var hinge_x: float = door_cx + 0.53
	var hinge: Node3D = Node3D.new()
	hinge.name = "HomeDoorHinge"
	# Raised 0.10 m so the leaf top (2.30 m) nearly meets the door head (2.35 m):
	# a small hinge clearance instead of the old 0.15 m open slot. The bottom edge
	# keeps 0.10 m over the threshold slab.
	hinge.position = Vector3(
		hinge_x, base_y + door_leaf_height * 0.5 + 0.10, z1 + 0.12 + door_leaf_thick
	)
	# Permanently open: the leaf starts rotated a full half turn, flat against the
	# exterior wall east of the doorway (see village_world's HOME_DOOR_OPEN_ANGLE).
	hinge.rotation.y = PI
	root.add_child(hinge)
	var leaf: MeshInstance3D = _box(
		hinge, "HomeDoorLeaf",
		Vector3(-door_leaf_width * 0.5, 0.0, -door_leaf_thick * 0.5),
		Vector3(door_leaf_width, door_leaf_height, door_leaf_thick), p["wood"]
	)
	# Decorative detail sits on the leaf's -Z face: the door is permanently open at
	# 180 degrees, so that face is the one turned toward the street (the +Z face rests
	# toward the wall). Panels/handle keep their authored offsets, mirrored — they sit
	# 0.017-0.05 m proud of the leaf into the hinge-knuckle gap, never touching the wall.
	for panel_y: float in [0.72, 1.63]:
		_box(
			leaf, "DoorPanel", Vector3(0.0, panel_y - door_leaf_height * 0.5, -(door_leaf_thick * 0.5 + 0.008)),
			Vector3(0.74, 0.58, 0.018), p["wood_dark"]
		)
	# Handle on the latch side (west/free edge of leaf), on the street-facing side.
	_box(
		leaf, "DoorHandlePlate",
		Vector3(-door_leaf_width * 0.5 + 0.12, -0.12, -(door_leaf_thick * 0.5 + 0.010)),
		Vector3(0.07, 0.16, 0.012), p["ridge"]
	)
	_box(
		leaf, "DoorHandle",
		Vector3(-door_leaf_width * 0.5 + 0.12, -0.16, -(door_leaf_thick * 0.5 + 0.028)),
		Vector3(0.03, 0.03, 0.045), p["ridge"]
	)
	for side: float in [-1.0, 1.0]:
		_box(
			root, "DoorJamb", Vector3(door_cx + side * 0.64, 1.28, z1 + 0.02),
			Vector3(0.10, 2.16, 0.16), p["wood_dark"], body
		)
	_box(
		root, "DoorHead", Vector3(door_cx, 2.38, z1 + 0.02),
		Vector3(1.40, 0.12, 0.16), p["wood_dark"]
	)
	_box(
		root, "DoorStepMat", Vector3(door_cx, 0.235, z1 - 0.35),
		Vector3(0.95, 0.02, 0.55), p["doormat"]
	)
	# Two front jalousie windows, width 1.34 (not 1.60): the frame head (width+0.14)
	# and sill (width+0.30) then stay within the 1.50 m wall openings instead of
	# swallowing the adjacent corner haligi.
	_jalousie(root, centre.x - 2.70, z1 + 0.02, 1.34, p)
	_jalousie(root, centre.x + 1.40, z1 + 0.02, 1.34, p)
	# Rear jalousie in the genuine back-wall opening (see _build_walls), facing the
	# back yard (yaw PI). The glass pane carries a collider, expressed in the frame's
	# own local space, so the opening stays shut to the player while reading as glazing
	# from both sides.
	var rear_frame: Node3D = _jalousie(root, centre.x, z0 - 0.02, 1.20, p, PI)
	WorldBuildingKit.local_box(
		body, rear_frame,
		AABB(Vector3(-0.55, -0.59, -0.0725), Vector3(1.10, 1.18, 0.025))
	)


static func _jalousie(
	root: Node3D, cx: float, z: float,
	width: float, p: Dictionary, yaw: float = 0.0
) -> Node3D:
	var frame: Node3D = Node3D.new()
	frame.name = "JalousieWindow"
	frame.position = Vector3(cx, 1.80, z)
	frame.rotation.y = yaw
	root.add_child(frame)
	# Offsets below are in the frame's LOCAL space (children of the yawed frame), so
	# outward is always local +Z; the yaw itself turns the whole assembly. (Deriving
	# outward from world yaw here would double-rotate a yaw-PI window inside-out.)
	var outward: Vector3 = Vector3(0.0, 0.0, 1.0)
	var back: Vector3 = -outward
	# Shaded glass set into the wall depth, with curtains just behind it.
	_box(
		frame, "WindowGlass", back * 0.06,
		Vector3(width - 0.10, 1.18, 0.025), p["glass"]
	)
	for side: float in [-1.0, 1.0]:
		_box(
			frame, "WindowCurtain",
			back * 0.12 + Vector3(side * width * 0.26, 0.0, 0.0),
			Vector3(width * 0.33, 1.10, 0.02), p["curtain"]
		)
	# Seven tilted slats give the horizontal jalousie read; not just a dark rectangle.
	for index: int in 7:
		var slat: MeshInstance3D = _box(
			frame, "JalousieSlat",
			outward * 0.05 + Vector3(0.0, -0.47 + float(index) * 0.157, 0.0),
			Vector3(width - 0.12, 0.035, 0.16), p["wood"]
		)
		slat.rotation.x = -0.38
	# Heavy timber frame and a stone sill, proud of the plaster.
	for side: float in [-1.0, 1.0]:
		_box(
			frame, "WindowJamb", outward * 0.07 + Vector3(side * width * 0.5, 0.0, 0.0),
			Vector3(0.11, 1.38, 0.16), p["wood_dark"]
		)
	for head_y: float in [-0.69, 0.69]:
		_box(
			frame, "WindowFrame", outward * 0.07 + Vector3(0.0, head_y, 0.0),
			Vector3(width + 0.14, 0.11, 0.16), p["wood_dark"]
		)
	_box(
		frame, "WindowSill", outward * 0.16 + Vector3(0.0, -0.76, 0.0),
		Vector3(width + 0.30, 0.09, 0.30), p["stone"]
	)
	return frame


static func _build_bamboo(
	root: Node3D, centre: Vector3, base_y: float, door_cx: float, p: Dictionary
) -> void:
	# The woven bamboo side-wall panels (dark backing, nine horizontal slats, timber
	# rails) were removed entirely: from the road/spawn approach and the garden side
	# they read as unwanted slatted shutter windows stuck on plain plaster. Both side
	# walls are clean continuous plaster now; only the front bamboo band below remains.
	# A bamboo band under the two front windows, split around the doorway: the band
	# originally ran continuous across the front wall at waist height, barring the
	# entrance like a ranch gate. It now runs only beneath the windows on both sides
	# of the door opening, ending clear of the doorway on each side.
	var band_y: float = base_y + 0.62
	var band_z: float = centre.z + 3.14
	for span: Vector2 in [
		Vector2(centre.x - 3.60, door_cx - 0.72), Vector2(door_cx + 0.72, centre.x + 1.00),
	]:
		_box(
			root, "FrontBambooBand",
			Vector3((span.x + span.y) * 0.5, band_y, band_z),
			Vector3(span.y - span.x, 0.30, 0.045), p["bamboo"]
		)
		var slat_count: int = maxi(1, int(round((span.y - span.x) / 0.29)))
		for index: int in slat_count:
			var fx: float = 0.5 if slat_count == 1 else float(index) / float(slat_count - 1)
			var sx: float = lerpf(span.x + 0.10, span.y - 0.10, fx)
			_box(
				root, "FrontBambooSlat",
				Vector3(sx, band_y, band_z + 0.03),
				Vector3(0.025, 0.28, 0.02), p["bamboo_dark"]
			)


# --- yard ---------------------------------------------------------------------

## --- sampayan (clothesline) -----------------------------------------------------
## Garments are shaped cloth grids (rows of left/right extents) with fabric folds and
## uneven hems, built once per kind and shared. Each garment hangs from a pivot on the
## line (rotation.y = PI/2 turns its local X width along the line's Z), with two small
## clothespins at its top corners; a looping AnimationPlayer sways the pivots gently.

static var _garment_mesh_cache: Dictionary = {}


static func _cloth_grid(
	tool: SurfaceTool, rows: Array, fold: float, hem_wave: float,
	scoop: float, corner_raise: float
) -> void:
	var cols: int = 7
	var grid: Array[PackedVector3Array] = []
	for ri: int in rows.size():
		var row: Vector3 = rows[ri]
		var t: float = float(ri) / float(maxi(1, rows.size() - 1))
		var pts: PackedVector3Array = PackedVector3Array()
		for j: int in cols:
			var f: float = float(j) / float(cols - 1)
			var x: float = lerpf(row.x, row.z, f)
			var y: float = row.y
			if ri == 0:
				y -= scoop * (1.0 - absf(f - 0.5) * 2.0)
			if ri == rows.size() - 1:
				y += hem_wave * sin(f * 9.0) + corner_raise * f
			var z: float = fold * sin(x * 16.0 + float(ri) * 0.9) * (0.3 + 0.7 * t) \
				+ 0.010 * sin(x * 30.0 + 1.7)
			pts.append(Vector3(x, y, z))
		grid.append(pts)
	for ri: int in rows.size() - 1:
		for j: int in cols - 1:
			tool.add_vertex(grid[ri][j])
			tool.add_vertex(grid[ri + 1][j])
			tool.add_vertex(grid[ri + 1][j + 1])
			tool.add_vertex(grid[ri][j])
			tool.add_vertex(grid[ri + 1][j + 1])
			tool.add_vertex(grid[ri][j + 1])


static func _garment_mesh(kind: String) -> ArrayMesh:
	if _garment_mesh_cache.has(kind):
		return _garment_mesh_cache[kind] as ArrayMesh
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"tee":
			_cloth_grid(tool, [
				Vector3(-0.10, 0.0, 0.10), Vector3(-0.17, -0.03, 0.17),
				Vector3(-0.24, -0.07, 0.24), Vector3(-0.30, -0.14, 0.30),
				Vector3(-0.305, -0.22, 0.305), Vector3(-0.22, -0.26, 0.22),
				Vector3(-0.215, -0.34, 0.215), Vector3(-0.23, -0.62, 0.23),
			], 0.018, 0.012, 0.035, 0.0)
		"sleeveless":
			_cloth_grid(tool, [
				Vector3(-0.09, 0.0, 0.09), Vector3(-0.16, -0.04, 0.16),
				Vector3(-0.20, -0.10, 0.20), Vector3(-0.175, -0.20, 0.175),
				Vector3(-0.185, -0.30, 0.185), Vector3(-0.20, -0.58, 0.20),
			], 0.016, 0.012, 0.030, 0.0)
		"shorts":
			_cloth_grid(tool, [
				Vector3(-0.20, 0.0, 0.20), Vector3(-0.21, -0.05, 0.21),
				Vector3(-0.215, -0.18, 0.215), Vector3(-0.22, -0.30, 0.22),
			], 0.014, 0.0, 0.0, 0.0)
			_cloth_grid(tool, [
				Vector3(-0.19, -0.28, -0.02), Vector3(-0.185, -0.38, -0.025), Vector3(-0.175, -0.48, -0.03),
			], 0.012, 0.010, 0.0, 0.0)
			_cloth_grid(tool, [
				Vector3(0.02, -0.28, 0.19), Vector3(0.025, -0.38, 0.185), Vector3(0.03, -0.48, 0.175),
			], 0.012, 0.010, 0.0, 0.0)
		"pants":
			_cloth_grid(tool, [
				Vector3(-0.21, 0.0, 0.21), Vector3(-0.22, -0.06, 0.22),
				Vector3(-0.215, -0.30, 0.215), Vector3(-0.21, -0.44, 0.21),
			], 0.014, 0.0, 0.0, 0.0)
			_cloth_grid(tool, [
				Vector3(-0.20, -0.42, -0.02), Vector3(-0.19, -0.65, -0.025), Vector3(-0.175, -0.98, -0.03),
			], 0.012, 0.008, 0.0, 0.0)
			_cloth_grid(tool, [
				Vector3(0.02, -0.42, 0.20), Vector3(0.025, -0.65, 0.19), Vector3(0.03, -0.98, 0.175),
			], 0.012, 0.008, 0.0, 0.0)
		"towel":
			_cloth_grid(tool, [
				Vector3(-0.27, 0.0, 0.27), Vector3(-0.28, -0.25, 0.28),
				Vector3(-0.27, -0.50, 0.27), Vector3(-0.26, -0.78, 0.26),
			], 0.030, 0.020, 0.0, 0.0)
		"handtowel":
			_cloth_grid(tool, [
				Vector3(-0.15, 0.0, 0.15), Vector3(-0.155, -0.18, 0.155), Vector3(-0.15, -0.36, 0.15),
			], 0.020, 0.012, 0.0, 0.05)
		_:
			_cloth_grid(tool, [
				Vector3(-0.18, 0.0, 0.18), Vector3(-0.185, -0.22, 0.185), Vector3(-0.18, -0.44, 0.18),
			], 0.025, 0.016, 0.0, 0.03)
	tool.index()
	tool.generate_normals()
	var mesh: ArrayMesh = tool.commit()
	_garment_mesh_cache[kind] = mesh
	return mesh


static func _sampayan(root: Node3D, line_x: float, z_from: float, z_to: float, p: Dictionary) -> void:
	# Six shaped garments on the line between the two posts: a wash-day mix of shirts,
	# shorts, pants and towels with irregular spacing. Each hangs from its own pivot
	# at line height so the sway animation turns it about its clothespins.
	var specs: Array = [
		["tee", "cloth_white", 0.62],
		["shorts", "cloth_sky", 0.44],
		["towel", "cloth_pink", 0.55],
		["pants", "cloth_blue", 0.44],
		["sleeveless", "cloth_yellow", 0.40],
		["handtowel", "cloth_lav", 0.30],
	]
	var total_w: float = 0.0
	for spec: Array in specs:
		total_w += float(spec[2])
	var span: float = (z_to - z_from) - 0.16
	var scale_w: float = minf(1.0, span / (total_w + 0.40))
	var pivots: Array[Node3D] = []
	var cursor: float = z_from + 0.08
	for i: int in specs.size():
		var spec: Array = specs[i]
		var w: float = float(spec[2]) * scale_w
		var centre_z: float = cursor + w * 0.5
		var pivot: Node3D = Node3D.new()
		pivot.name = "SampayanGarment%d" % i
		pivot.position = Vector3(line_x, 1.78, centre_z)
		root.add_child(pivot)
		pivot.rotation.y = PI * 0.5 + 0.05 * sin(float(i) * 2.7)
		pivot.scale.x = scale_w
		var garment: MeshInstance3D = MeshInstance3D.new()
		garment.name = "Garment"
		garment.mesh = _garment_mesh(str(spec[0]))
		garment.material_override = p[str(spec[1])] as Material
		pivot.add_child(garment)
		for pin_side: float in [-1.0, 1.0]:
			var pin: MeshInstance3D = MeshInstance3D.new()
			pin.name = "Clothespin"
			var pin_mesh: BoxMesh = BoxMesh.new()
			pin_mesh.size = Vector3(0.030, 0.10, 0.022)
			pin.mesh = pin_mesh
			pin.material_override = p["wood_dark"] as Material
			pin.position = Vector3(pin_side * float(spec[2]) * 0.36, 0.02, 0.0)
			pivot.add_child(pin)
		pivots.append(pivot)
		cursor += w + 0.07 + 0.03 * (0.5 + 0.5 * sin(float(i) * 2.3))
	# Subtle wind: each pivot sways a few degrees about its pins on its own phase.
	# The posts and line are not animated; garments only.
	var sway_player: AnimationPlayer = AnimationPlayer.new()
	sway_player.name = "SampayanSway"
	root.add_child(sway_player)
	var anim: Animation = Animation.new()
	anim.length = 5.0
	anim.loop_mode = Animation.LOOP_LINEAR
	for i: int in pivots.size():
		var track: int = anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(track, NodePath("%s:rotation" % pivots[i].name))
		anim.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		var base_yaw: float = PI * 0.5 + 0.05 * sin(float(i) * 2.7)
		for k: int in 5:
			var t: float = float(k) * 1.25
			var sway_x: float = 0.045 * sin(float(i) * 1.7 + t * 1.2566)
			var sway_z: float = 0.030 * sin(float(i) * 2.9 + 1.3 + t * 1.2566)
			anim.track_insert_key(track, t, Vector3(sway_x, base_yaw, sway_z))
	var lib: AnimationLibrary = AnimationLibrary.new()
	lib.add_animation("sway", anim)
	sway_player.add_animation_library("", lib)
	sway_player.autoplay = "sway"


static func _build_yard(
	root: Node3D, body: StaticBody3D, centre: Vector3, door_cx: float,
	x0: float, x1: float, z0: float, z1: float, p: Dictionary
) -> void:
	# Compacted-earth path from the fence gate to the veranda steps.
	for index: int in 4:
		_box(
			root, "YardPathStone",
			Vector3(door_cx, 0.012, z1 + 3.95 + float(index) * 0.30),
			Vector3(1.70, 0.024, 0.24), p["path"]
		)
	# A blue water storage drum on the east side of the deck.
	_cylinder(root, "WaterDrum", Vector3(centre.x + 4.55, 0.46, z1 + 1.35),
		0.36, 0.36, 0.92, p["drum"], 10, body)
	for ring_y: float in [0.20, 0.72]:
		_cylinder(root, "WaterDrumRing", Vector3(centre.x + 4.55, ring_y, z1 + 1.35),
			0.375, 0.375, 0.035, p["ridge"], 10)
	_cylinder(root, "WaterDrumTap", Vector3(centre.x + 4.18, 0.30, z1 + 1.35),
		0.035, 0.035, 0.16, p["ridge"], 6)
	# Clothesline on the east side of the yard, clear of the door path and the signpost.
	for post_z: float in [z1 + 0.20, z1 + 3.40]:
		_box(root, "ClotheslinePost", Vector3(x1 + 2.20, 0.96, post_z),
			Vector3(0.10, 1.92, 0.10), p["wood_dark"], body)
	var line: MeshInstance3D = _cylinder(
		root, "Clothesline", Vector3(x1 + 2.20, 1.78, z1 + 1.80),
		0.012, 0.012, 3.30, p["ridge"], 5
	)
	line.rotation.x = PI * 0.5
	_sampayan(root, x1 + 2.20, z1 + 0.20, z1 + 3.40, p)
	# The coconut palm and banana plants were removed by design decision: the yard
	# stays open around the house, framed by the fence, flowers and garden only.
	# Small vegetable garden with stone-edged beds and rows of greens.
	_vegetable_garden(root, Vector3(x1 + 1.30, 0.0, z0 + 4.10), p)
	# Reuse the project's low-poly nature models for the soft, non-colliding greenery.
	_plant(root, "bush_flowering", Vector3(x0 - 0.70, 0.0, z1 + 3.25), 0.85)
	_plant(root, "flower_group", Vector3(x0 - 0.85, 0.0, z1 + 5.10), 0.48)
	_plant(root, "bush_flowering", Vector3(x1 + 0.85, 0.0, z1 + 4.35), 0.80)
	_plant(root, "grass_short", Vector3(door_cx - 2.40, 0.0, z1 + 4.00), 1.00)
	_plant(root, "grass_tall", Vector3(door_cx + 2.40, 0.0, z1 + 3.80), 0.95)
	# A few stones bordering the flowering plants.
	for stone_x: float in [x0 - 1.45, x0 - 0.10, x1 + 0.30, x1 + 1.40]:
		_box(root, "GardenStone", Vector3(stone_x, 0.06, z1 + (5.0 if stone_x < centre.x else 4.3)),
			Vector3(0.30, 0.12, 0.22), p["stone"])
	# Slippers by the door, and a broom leaning against a veranda post.
	for side: float in [-1.0, 1.0]:
		_box(root, "Slipper", Vector3(door_cx - 0.85 + side * 0.24, 0.028, z1 + 4.85),
			Vector3(0.18, 0.055, 0.42), p["wood_dark"])
	var broom: MeshInstance3D = _cylinder(
		root, "BroomHandle", Vector3(centre.x + 2.86, 0.72, z1 + 2.90),
		0.028, 0.028, 1.55, p["wood"], 6
	)
	broom.rotation.x = 0.22
	_box(root, "BroomBristles", Vector3(centre.x + 2.86, 0.10, z1 + 2.72),
		Vector3(0.30, 0.20, 0.16), p["bamboo"])
	# Low timber perimeter fence on the sides and rear. The front line (three imported
	# panels and the gate) is built by VillageWorld so its existing collision test still holds.
	_perimeter(root, body, centre, x0, x1, z0, z1, door_cx, p)


static func _potted_plant(root: Node3D, at: Vector3, scale: float, p: Dictionary) -> void:
	var pot_height: float = 0.30 * scale
	_cylinder(root, "FlowerPot", at + Vector3(0.0, pot_height * 0.5, 0.0),
		0.19 * scale, 0.23 * scale, pot_height, p["wood_dark"], 8)
	var foliage: MeshInstance3D = _cylinder(
		root, "PotFoliage", at + Vector3(0.0, pot_height + 0.26 * scale, 0.0),
		0.26 * scale, 0.10 * scale, 0.52 * scale, p["leaf"], 7
	)
	foliage.rotation.y = 0.4
	_box(root, "PotFlower", at + Vector3(0.0, pot_height + 0.50 * scale, 0.0),
		Vector3(0.12 * scale, 0.08 * scale, 0.12 * scale), p["flower_red"])


static func _vegetable_garden(root: Node3D, at: Vector3, p: Dictionary) -> void:
	_box(root, "GardenBed", at + Vector3(0.0, 0.06, 0.0),
		Vector3(2.30, 0.12, 1.90), p["soil"])
	for side: float in [-1.0, 1.0]:
		_box(root, "GardenBorderX", at + Vector3(0.0, 0.11, side * 0.99),
			Vector3(2.45, 0.14, 0.12), p["stone"])
		_box(root, "GardenBorderZ", at + Vector3(side * 1.20, 0.11, 0.0),
			Vector3(0.12, 0.14, 2.05), p["stone"])
	for row: int in 3:
		for column: int in 5:
			_cylinder(
				root, "Vegetable",
				at + Vector3(-0.85 + float(column) * 0.43, 0.28, -0.60 + float(row) * 0.60),
				0.11, 0.04, 0.30, p["leaf_light"], 5
			)


static func _plant(root: Node3D, key: String, at: Vector3, scale: float) -> void:
	var packed: PackedScene = ModelLibrary.nature(key)
	if packed == null:
		return
	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		return
	instance.position = at
	instance.scale = Vector3.ONE * scale
	root.add_child(instance)


static func _perimeter(
	root: Node3D, body: StaticBody3D, centre: Vector3,
	x0: float, x1: float, z0: float, _z1: float, door_cx: float, p: Dictionary
) -> void:
	# One closed koral rectangle in a single construction: dark timber posts (collided)
	# at ~1.05 m spacing with two horizontal rails. West run sits just outside the side
	# wall but clear of the road shoulder; east run encloses the garden and clothesline.
	# The front run matches the sides exactly (same posts, rails, spacing and materials)
	# with the 2.4 m gate gap on the door axis; its rails carry colliders as the old
	# imported front panels did, so the front fence stays solid outside the gate.
	var west_x: float = x0 - 0.45
	var east_x: float = x1 + 3.20
	var back_z: float = z0 - 2.10
	var front_z: float = centre.z + 8.00
	for px: float in [west_x, east_x]:
		for rail_y: float in [0.42, 0.86]:
			_box(root, "YardFenceRail", Vector3(px, rail_y, (back_z + front_z) * 0.5),
				Vector3(0.09, 0.075, front_z - back_z), p["wood_dark"])
		var count: int = maxi(1, int(round((front_z - back_z) / 1.05)))
		for index: int in range(1, count):
			_box(
				root, "YardFencePost",
				Vector3(px, 0.52, back_z + (front_z - back_z) * float(index) / float(count)),
				Vector3(0.11, 1.04, 0.11), p["wood"], body
			)
	for rail_y: float in [0.42, 0.86]:
		_box(root, "YardFenceRail", Vector3((west_x + east_x) * 0.5, rail_y, back_z),
			Vector3(east_x - west_x, 0.075, 0.09), p["wood_dark"])
	var count_x: int = maxi(1, int(round((east_x - west_x) / 1.05)))
	for index: int in count_x + 1:
		_box(
			root, "YardFencePost",
			Vector3(west_x + (east_x - west_x) * float(index) / float(count_x), 0.52, back_z),
			Vector3(0.11, 1.04, 0.11), p["wood"], body
		)
	var gate_half: float = 1.20
	var front_spans: Array[Vector2] = [
		Vector2(west_x, door_cx - gate_half), Vector2(door_cx + gate_half, east_x),
	]
	for span: Vector2 in front_spans:
		var span_len: float = span.y - span.x
		for rail_y: float in [0.42, 0.86]:
			_box(
				root, "YardFenceRail", Vector3((span.x + span.y) * 0.5, rail_y, front_z),
				Vector3(span_len, 0.075, 0.09), p["wood_dark"], body
			)
		var span_count: int = maxi(1, int(round(span_len / 1.05)))
		for index: int in span_count + 1:
			_box(
				root, "YardFencePost",
				Vector3(span.x + span_len * float(index) / float(span_count), 0.52, front_z),
				Vector3(0.11, 1.04, 0.11), p["wood"], body
			)


# --- interior furnishing ------------------------------------------------------

## Furnishes the HOME interior as a cozy modern Filipino provincial family sala/dining/kitchen.
## Furniture is placed inside the 8m x 6m room (x 5.2..12.8, z 1.2..6.8, floor y=base_y).
## Big items get simple box colliders; small decor does not. Doorway at x=door_cx, z=z1 is kept clear.
static func _build_interior(
	root: Node3D, body: StaticBody3D, _centre: Vector3,
	_x0: float, _x1: float, z0: float, z1: float, door_cx: float, base_y: float, p: Dictionary
) -> void:
	var fy: float = base_y  # floor top
	# Clear path: keep x 7.2..8.8, z 4.0..z1 open for entry/exit.
	_build_sala(root, body, fy, z0, z1, door_cx, p)
	_build_dining(root, body, fy, z0, p)
	_build_kitchen(root, body, fy, z0, p)
	_build_interior_decor(root, fy, z0, z1, door_cx, p)


static func _build_sala(
	root: Node3D, body: StaticBody3D, fy: float, z0: float, _z1: float, _door_cx: float, p: Dictionary
) -> void:
	# Living room on the west/front side. Sofa faces east, away from west wall.
	var sofa_x: float = 5.85
	var sofa_z: float = 5.2
	# Sofa base/frame
	_box(root, "SofaBase", Vector3(sofa_x, fy + 0.22, sofa_z), Vector3(1.05, 0.28, 2.10), p["wood_warm"], body)
	var sofa_col: MeshInstance3D = _box(root, "SofaCollision", Vector3(sofa_x, fy + 0.55, sofa_z), Vector3(1.00, 0.75, 2.00), p["wood_warm"], body)
	sofa_col.visible = false
	_box(root, "SofaSeat", Vector3(sofa_x + 0.08, fy + 0.40, sofa_z), Vector3(0.82, 0.12, 1.95), p["fabric_beige"])
	_box(root, "SofaBack", Vector3(sofa_x - 0.38, fy + 0.62, sofa_z), Vector3(0.18, 0.52, 2.00), p["fabric_beige"])
	_box(root, "SofaArmL", Vector3(sofa_x - 0.05, fy + 0.52, sofa_z - 0.98), Vector3(0.85, 0.30, 0.14), p["wood_warm"])
	_box(root, "SofaArmR", Vector3(sofa_x - 0.05, fy + 0.52, sofa_z + 0.98), Vector3(0.85, 0.30, 0.14), p["wood_warm"])
	# Cushions
	for cz: float in [sofa_z - 0.55, sofa_z + 0.55]:
		_box(root, "SofaCushion", Vector3(sofa_x - 0.18, fy + 0.58, cz), Vector3(0.22, 0.28, 0.55), p["fabric_green"])
	_box(root, "SofaCushionMid", Vector3(sofa_x - 0.18, fy + 0.56, sofa_z), Vector3(0.20, 0.24, 0.45), p["fabric_rust"])

	# Armchair facing slightly inward, near front-west corner
	var ac_x: float = 6.1
	var ac_z: float = 3.55
	_box(root, "ArmchairBase", Vector3(ac_x, fy + 0.20, ac_z), Vector3(0.85, 0.24, 0.85), p["wood_warm"], body)
	var ac_col: MeshInstance3D = _box(root, "ArmchairCollision", Vector3(ac_x, fy + 0.48, ac_z), Vector3(0.80, 0.60, 0.80), p["wood_warm"], body)
	ac_col.visible = false
	_box(root, "ArmchairSeat", Vector3(ac_x, fy + 0.36, ac_z), Vector3(0.72, 0.10, 0.72), p["fabric_beige"])
	_box(root, "ArmchairBack", Vector3(ac_x - 0.30, fy + 0.56, ac_z), Vector3(0.16, 0.44, 0.78), p["fabric_beige"])
	for sz: float in [-0.36, 0.36]:
		_box(root, "ArmchairArm", Vector3(ac_x - 0.02, fy + 0.46, ac_z + sz), Vector3(0.70, 0.22, 0.10), p["wood_warm"])

	# Coffee table in front of sofa
	var ct_x: float = 7.15
	var ct_z: float = 5.1
	_box(root, "CoffeeTableTop", Vector3(ct_x, fy + 0.38, ct_z), Vector3(0.90, 0.06, 0.55), p["wood_table"], body)
	var ct_col: MeshInstance3D = _box(root, "CoffeeTableCollision", Vector3(ct_x, fy + 0.38, ct_z), Vector3(0.86, 0.55, 0.50), p["wood_table"], body)
	ct_col.visible = false
	for lx: float in [-0.38, 0.38]:
		for lz: float in [-0.22, 0.22]:
			_box(root, "CoffeeTableLeg", Vector3(ct_x + lx, fy + 0.19, ct_z + lz), Vector3(0.06, 0.38, 0.06), p["wood_dark"])
	# Small decor on coffee table (no collision)
	_box(root, "TableBook", Vector3(ct_x - 0.15, fy + 0.43, ct_z - 0.05), Vector3(0.22, 0.04, 0.16), p["book_red"])
	_box(root, "TableBook2", Vector3(ct_x - 0.12, fy + 0.47, ct_z - 0.04), Vector3(0.20, 0.035, 0.14), p["book_blue"])

	# Woven rug under sala set (no collision)
	_box(root, "SalaRug", Vector3(6.75, fy + 0.008, 4.7), Vector3(2.40, 0.016, 2.20), p["rug_warm"])
	_box(root, "SalaRugBorder", Vector3(6.75, fy + 0.012, 4.7), Vector3(2.10, 0.016, 1.90), p["rug_pattern"])
	_box(root, "SalaRugCenter", Vector3(6.75, fy + 0.014, 4.7), Vector3(1.50, 0.016, 1.30), p["rug_warm"])

	# TV stand against north wall, facing south toward sala
	var tv_x: float = 6.6
	var tv_z: float = z0 + 0.55
	_box(root, "TVStand", Vector3(tv_x, fy + 0.32, tv_z), Vector3(1.40, 0.44, 0.45), p["wood_warm"], body)
	_box(root, "TVStandShelf", Vector3(tv_x, fy + 0.18, tv_z + 0.05), Vector3(1.30, 0.04, 0.34), p["wood_dark"])
	# TV
	_box(root, "TVFrame", Vector3(tv_x, fy + 0.82, tv_z), Vector3(1.10, 0.66, 0.06), p["tv_frame"])
	_box(root, "TVScreen", Vector3(tv_x, fy + 0.82, tv_z + 0.035), Vector3(1.00, 0.56, 0.02), p["screen"])
	# Small decor on TV stand (no collision)
	_box(root, "TVDecorVase", Vector3(tv_x + 0.52, fy + 0.60, tv_z), Vector3(0.10, 0.18, 0.10), p["ceramic"])
	_cylinder(root, "TVDecorPlant", Vector3(tv_x - 0.52, fy + 0.62, tv_z), 0.07, 0.05, 0.14, p["leaf"], 6)

	# Indoor plant near sala corner (no collision)
	_cylinder(root, "SalaPlantPot", Vector3(5.45, fy + 0.18, z0 + 0.55), 0.14, 0.17, 0.36, p["wood_dark"], 8)
	_cylinder(root, "SalaPlantLeaf", Vector3(5.45, fy + 0.50, z0 + 0.55), 0.22, 0.08, 0.46, p["leaf"], 7)
static func _build_dining(
	root: Node3D, body: StaticBody3D, fy: float, z0: float, p: Dictionary
) -> void:
	# Compact dining set on the right-back side, clear of the centre entry path.
	var tx: float = 10.7
	var tz: float = 3.5
	# Table
	_box(root, "DiningTableTop", Vector3(tx, fy + 0.74, tz), Vector3(1.30, 0.07, 0.85), p["wood_table"], body)
	for lx: float in [-0.55, 0.55]:
		for lz: float in [-0.34, 0.34]:
			_box(root, "DiningTableLeg", Vector3(tx + lx, fy + 0.37, tz + lz), Vector3(0.07, 0.74, 0.07), p["wood_dark"])
	# Four chairs (axis-aligned colliders; simple visual backs facing table)
	var chair_positions: Array[Vector3] = [
		Vector3(tx - 0.95, 0.0, tz),
		Vector3(tx + 0.95, 0.0, tz),
		Vector3(tx, 0.0, tz - 0.72),
		Vector3(tx, 0.0, tz + 0.72),
	]
	var chair_backs: Array[Vector3] = [
		Vector3(-0.19, 0.0, 0.0),
		Vector3(0.19, 0.0, 0.0),
		Vector3(0.0, 0.0, -0.19),
		Vector3(0.0, 0.0, 0.19),
	]
	var chair_back_sizes: Array[Vector3] = [
		Vector3(0.06, 0.50, 0.42),
		Vector3(0.06, 0.50, 0.42),
		Vector3(0.42, 0.50, 0.06),
		Vector3(0.42, 0.50, 0.06),
	]
	for ci: int in chair_positions.size():
		var cp: Vector3 = chair_positions[ci]
		_box(root, "ChairSeat%d" % ci, Vector3(cp.x, fy + 0.44, cp.z), Vector3(0.46, 0.06, 0.46), p["wood_warm"], body)
		var bo: Vector3 = chair_backs[ci]
		var bs: Vector3 = chair_back_sizes[ci]
		_box(root, "ChairBack%d" % ci, Vector3(cp.x + bo.x, fy + 0.72, cp.z + bo.z), bs, p["wood_warm"])
		for lx: float in [-0.18, 0.18]:
			for lz: float in [-0.18, 0.18]:
				_box(root, "ChairLeg%d" % ci, Vector3(cp.x + lx, fy + 0.22, cp.z + lz), Vector3(0.05, 0.44, 0.05), p["wood_dark"])
	# Table setting (no collision)
	_box(root, "TableRunner", Vector3(tx, fy + 0.785, tz), Vector3(0.90, 0.015, 0.30), p["fabric_rust"])
	_cylinder(root, "CenterpieceVase", Vector3(tx, fy + 0.86, tz), 0.07, 0.05, 0.14, p["ceramic"], 8)
	_cylinder(root, "CenterpieceFlower", Vector3(tx, fy + 0.96, tz), 0.10, 0.04, 0.12, p["flower_yellow"], 6)
	for sx: float in [-0.35, 0.35]:
		_cylinder(root, "DiningPlate", Vector3(tx + sx, fy + 0.79, tz), 0.11, 0.11, 0.015, p["ceramic"], 10)
		_cylinder(root, "DiningGlass", Vector3(tx + sx, fy + 0.83, tz + 0.18), 0.035, 0.03, 0.08, p["glass"], 8)

	# Small dining cabinet against east wall (no doorway conflict)
	_box(root, "DiningCabinet", Vector3(12.45, fy + 0.55, 4.8), Vector3(0.55, 1.10, 0.90), p["wood_warm"], body)
	_box(root, "CabinetShelf", Vector3(12.30, fy + 0.85, 4.8), Vector3(0.02, 0.40, 0.80), p["wood_dark"])
	_cylinder(root, "CabinetDecor", Vector3(12.35, fy + 1.18, 4.65), 0.06, 0.05, 0.12, p["ceramic"], 8)


static func _build_kitchen(
	root: Node3D, body: StaticBody3D, fy: float, z0: float, p: Dictionary
) -> void:
	# Kitchen corner along the north wall, right side, clear of TV stand.
	var kx: float = 10.6
	var kz: float = z0 + 0.55
	# Counter
	_box(root, "KitchenCounter", Vector3(kx, fy + 0.45, kz), Vector3(2.20, 0.90, 0.65), p["wood_warm"], body)
	_box(root, "KitchenCounterTop", Vector3(kx, fy + 0.92, kz), Vector3(2.30, 0.05, 0.72), p["ceramic"])
	# Upper shelf/cabinet
	_box(root, "KitchenUpperShelf", Vector3(kx, fy + 1.75, z0 + 0.28), Vector3(2.00, 0.08, 0.30), p["wood_warm"])
	_box(root, "KitchenUpperBack", Vector3(kx, fy + 1.95, z0 + 0.18), Vector3(2.00, 0.45, 0.04), p["wood_dark"])
	# Appliances/props on counter (no collision)
	_box(root, "RiceCooker", Vector3(kx - 0.65, fy + 1.08, kz), Vector3(0.28, 0.30, 0.28), p["ceramic"])
	_box(root, "RiceCookerLid", Vector3(kx - 0.65, fy + 1.25, kz), Vector3(0.24, 0.05, 0.24), p["metal"])
	_cylinder(root, "CookingPot", Vector3(kx - 0.15, fy + 1.02, kz + 0.05), 0.14, 0.12, 0.16, p["metal"], 10)
	_cylinder(root, "PotLid", Vector3(kx - 0.15, fy + 1.12, kz + 0.05), 0.15, 0.15, 0.03, p["metal"], 10)
	_cylinder(root, "WaterContainer", Vector3(kx + 0.75, fy + 1.12, kz), 0.16, 0.14, 0.38, p["drum"], 10)
	# Utensils and small items
	_cylinder(root, "UtensilHolder", Vector3(kx + 0.30, fy + 1.02, kz - 0.10), 0.07, 0.06, 0.14, p["ceramic"], 8)
	for ux: float in [-0.03, 0.0, 0.03]:
		_box(root, "Utensil", Vector3(kx + 0.30 + ux, fy + 1.14, kz - 0.10), Vector3(0.015, 0.18, 0.015), p["wood_dark"])
	# Plates/bowls on upper shelf (no collision)
	for px: float in [-0.70, -0.45, -0.20]:
		_cylinder(root, "ShelfPlate", Vector3(kx + px, fy + 1.82, z0 + 0.26), 0.09, 0.09, 0.015, p["ceramic"], 10)
	_cylinder(root, "ShelfBowl", Vector3(kx + 0.20, fy + 1.83, z0 + 0.26), 0.10, 0.07, 0.07, p["ceramic"], 10)


static func _build_interior_decor(
	root: Node3D, fy: float, z0: float, z1: float, door_cx: float, p: Dictionary
) -> void:
	# Wall clock on north wall above TV area
	_cylinder(root, "WallClock", Vector3(6.6, fy + 2.35, z0 + 0.14), 0.22, 0.22, 0.05, p["clock_white"], 12)
	_box(root, "ClockHandH", Vector3(6.6, fy + 2.35, z0 + 0.17), Vector3(0.12, 0.02, 0.01), p["wood_dark"])
	_box(root, "ClockHandM", Vector3(6.6, fy + 2.41, z0 + 0.17), Vector3(0.02, 0.14, 0.01), p["wood_dark"])
	# Picture frames on east wall (interior side)
	for i: int in 3:
		var pz: float = 2.2 + float(i) * 1.4
		var py: float = fy + 1.95 + float(i % 2) * 0.15
		_box(root, "PictureFrame%d" % i, Vector3(12.72, py, pz), Vector3(0.03, 0.45, 0.35), p["wood_dark"])
		_box(root, "PictureInner%d" % i, Vector3(12.70, py, pz), Vector3(0.02, 0.36, 0.27), p["fabric_beige"])
	# Small wall shelf on west wall
	_box(root, "WallShelf", Vector3(5.18, fy + 1.75, 3.2), Vector3(0.18, 0.04, 0.80), p["wood_warm"])
	_cylinder(root, "ShelfPlantPot", Vector3(5.20, fy + 1.84, 3.0), 0.06, 0.07, 0.10, p["ceramic"], 8)
	_cylinder(root, "ShelfPlant", Vector3(5.20, fy + 1.94, 3.0), 0.09, 0.03, 0.12, p["leaf_light"], 6)
	# Curtains are already on windows; add a small floor plant near dining
	_cylinder(root, "DiningPlantPot", Vector3(12.35, fy + 0.18, 2.2), 0.14, 0.17, 0.36, p["wood_dark"], 8)
	_cylinder(root, "DiningPlantLeaf", Vector3(12.35, fy + 0.52, 2.2), 0.24, 0.08, 0.50, p["leaf"], 7)
	# Doormat inside is already present near door; keep entrance clear.
	# Small ceiling light (simple warm fixture, no shadow-casting light node to stay GL-safe)
	_cylinder(root, "CeilingLight", Vector3(9.0, fy + 2.78, 4.0), 0.28, 0.28, 0.08, p["clock_white"], 10)
	_cylinder(root, "CeilingLightGlow", Vector3(9.0, fy + 2.72, 4.0), 0.22, 0.22, 0.04, p["flower_yellow"], 10)
