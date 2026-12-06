class_name SchoolCampus
extends RefCounted
## MAGLAMBING INTEGRATED SCHOOL - production Day-8 campus (layout-redesign pass).
##
## Master plan: four separate buildings around a central playground.
##   West column  (facing +X, corridor toward playground): D admin front, C LRC back.
##   East column  (facing +X, rear toward playground):     A academic front, B 4-class back.
##   Central playground: clear x ~18..32, z ~-157..-133 (~14m wide, ~24m deep) between columns.
##   Gate/courtyard at south (z ~-127), walkways around playground perimeter.
##
## Hard constraints respected: road keep-clear |x| < 6.5, world x <= 45, z >= -196.

const CREAM := Color(0.94, 0.90, 0.77)
const CREAM_DARK := Color(0.83, 0.77, 0.61)
const ROOF_GREEN := Color(0.36, 0.62, 0.42)
const DOOR_GREEN := Color(0.20, 0.42, 0.27)
const RAIL_GREEN := Color(0.24, 0.48, 0.31)
const CONCRETE := Color(0.78, 0.77, 0.71)
const GLASS := Color(0.30, 0.47, 0.50)
const BOARD := Color(0.12, 0.20, 0.16)
const WHITE := Color(0.97, 0.97, 0.94)
const WOOD := Color(0.48, 0.33, 0.18)
const GRASS_PLAY := Color(0.42, 0.62, 0.34)

const WALL_H: float = 3.30
const WALL_T: float = 0.25
const FLOOR_H: float = 3.60
const DOOR_W: float = 0.90
const DOOR_H: float = 2.10
const ROOM_DEPTH: float = 8.00
const ROOM_Z: float = -2.00
const FRONT_Z: float = 2.00
const CORRIDOR_Z: float = 3.70

## Clearance boxes include corridors, canopies, stairs and 2m margin.
## A/D at centre x 12.5 yaw 90: world x 6.5..17.9. A/B at centre x 38.5 yaw 90: world x 32.5..43.9.
const BUILDING_CLEARANCES: Array[AABB] = [
	AABB(Vector3(4.5, -1.0, -159.0), Vector3(15.5, 14.0, 32.0)),   # D
	AABB(Vector3(4.5, -1.0, -192.0), Vector3(15.5, 14.0, 34.0)),   # C
	AABB(Vector3(30.5, -1.0, -158.0), Vector3(16.0, 16.0, 30.0)),  # A + end stair bays
	AABB(Vector3(30.5, -1.0, -192.0), Vector3(15.5, 14.0, 34.0)),  # B
	AABB(Vector3(18.0, -1.0, -133.0), Vector3(14.0, 14.0, 12.0)),  # gate/arrival
]

static var _unit_box: BoxMesh = null
static var _materials: Dictionary = {}


static func building_clear(point: Vector3, margin: float = 0.0) -> bool:
	var ground: Vector3 = Vector3(point.x, 0.0, point.z)
	for box: AABB in BUILDING_CLEARANCES:
		var expanded: AABB = AABB(box.position - Vector3(margin, 0.0, margin), box.size + Vector3(margin * 2.0, 0.0, margin * 2.0))
		if expanded.has_point(ground):
			return false
	return true


static func _mat(color: Color) -> StandardMaterial3D:
	var key: String = color.to_html(false)
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var material: StandardMaterial3D = WorldBuildingKit.flat_material(color)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material


static func _box(
	parent: Node3D, name: String, centre: Vector3, size: Vector3,
	color: Color, body: StaticBody3D = null, collide: bool = false, rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = _unit_box
	mesh.position = centre
	mesh.scale = size
	mesh.rotation = rot
	mesh.material_override = _mat(color)
	parent.add_child(mesh)
	if collide and body != null:
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = centre
		shape.rotation = rot
		body.add_child(shape)
	return mesh


static func _sign(
	parent: Node3D, text: String, centre: Vector3, width: float, height: float
) -> void:
	_box(parent, "Sign_%s" % text, centre, Vector3(width, height, 0.08), WOOD)
	var label: Label3D = Label3D.new()
	label.name = "Label_%s" % text
	label.text = text
	label.font_size = 96
	label.pixel_size = width / (float(text.length()) * 62.0 + 90.0)
	label.outline_size = 10
	label.modulate = WHITE
	label.outline_modulate = Color(0.12, 0.09, 0.05)
	label.position = centre + Vector3(0.0, 0.0, 0.06)
	parent.add_child(label)


static func _window(parent: Node3D, centre: Vector3, width: float, height: float) -> void:
	_box(parent, "WindowFrame", centre, Vector3(width, height, 0.08), DOOR_GREEN)
	_box(parent, "WindowPane", centre + Vector3(0.0, 0.0, 0.05),
		Vector3(width - 0.10, height - 0.10, 0.06), GLASS)
	for i: int in 3:
		_box(parent, "Louvre", centre + Vector3(0.0, -height * 0.30 + float(i) * height * 0.30, 0.10),
			Vector3(width - 0.10, 0.06, 0.05), CREAM)


static func _furniture(parent: Node3D, prefix: String, cx: float, cy: float, room_w: float, theme: String) -> void:
	_box(parent, "%s_Board" % prefix, Vector3(cx, cy + 1.85, -5.84),
		Vector3(minf(3.2, room_w * 0.70), 1.30, 0.08), BOARD)
	_box(parent, "%s_TeacherTable" % prefix, Vector3(cx, cy + 0.78, -4.60),
		Vector3(minf(1.60, room_w * 0.40), 0.08, 0.70), WOOD)
	var cols: int = 3 if room_w >= 6.5 else 2
	for row: int in 3:
		for col: int in cols:
			var dx: float = (float(col) - float(cols - 1) * 0.5) * (room_w * 0.29)
			var dz: float = -2.70 + float(row) * 1.25
			_box(parent, "%s_Desk_%d_%d" % [prefix, row, col], Vector3(cx + dx, cy + 0.62, dz),
				Vector3(0.78, 0.07, 0.52), WOOD)
			_box(parent, "%s_Chair_%d_%d" % [prefix, row, col], Vector3(cx + dx, cy + 0.40, dz + 0.55),
				Vector3(0.42, 0.66, 0.10), CREAM_DARK)
	if theme == "library" or theme == "reading":
		for i: int in 3:
			_box(parent, "%s_Shelf_%d" % [prefix, i],
				Vector3(cx - room_w * 0.40, cy + 1.10, -3.6 + float(i) * 2.2),
				Vector3(0.35, 2.20, 1.20), WOOD)
		_box(parent, "%s_ReadingTable" % prefix, Vector3(cx + room_w * 0.12, cy + 0.72, -1.0),
			Vector3(room_w * 0.45, 0.08, 1.10), WOOD)
	elif theme == "computer":
		for i: int in 4:
			var dx: float = (float(i) - 1.5) * (room_w * 0.22)
			_box(parent, "%s_ComputerDesk_%d" % [prefix, i], Vector3(cx + dx, cy + 0.74, -2.4),
				Vector3(room_w * 0.19, 0.08, 0.62), CREAM_DARK)
			_box(parent, "%s_Monitor_%d" % [prefix, i], Vector3(cx + dx, cy + 1.06, -2.55),
				Vector3(0.52, 0.42, 0.08), BOARD)
	elif theme == "science":
		for i: int in 3:
			_box(parent, "%s_Bench_%d" % [prefix, i],
				Vector3(cx + (float(i) - 1.0) * room_w * 0.28, cy + 0.78, -2.4),
				Vector3(room_w * 0.25, 0.10, 0.75), CONCRETE)
	elif theme == "office" or theme == "faculty" or theme == "guidance":
		_box(parent, "%s_Cabinet" % prefix, Vector3(cx + room_w * 0.34, cy + 0.75, -5.0),
			Vector3(0.50, 1.50, 0.80), CREAM_DARK)
		_box(parent, "%s_VisitorChair" % prefix, Vector3(cx - room_w * 0.25, cy + 0.42, -3.8),
			Vector3(0.46, 0.70, 0.46), WOOD)
	elif theme == "clinic":
		_box(parent, "%s_ExamBed" % prefix, Vector3(cx + room_w * 0.20, cy + 0.48, -4.4),
			Vector3(0.85, 0.12, 1.90), WHITE)
		_box(parent, "%s_MedicalCabinet" % prefix, Vector3(cx - room_w * 0.32, cy + 0.80, -5.4),
			Vector3(0.45, 1.50, 0.80), CREAM_DARK)
		_sign(parent, "FIRST AID", Vector3(cx, cy + 2.20, -5.70), 1.80, 0.40)
	elif theme == "canteen":
		_box(parent, "%s_Counter" % prefix, Vector3(cx, cy + 0.72, -4.8),
			Vector3(room_w * 0.65, 0.14, 0.60), CREAM_DARK)
		for i: int in 2:
			_box(parent, "%s_Table_%d" % [prefix, i],
				Vector3(cx + (float(i) - 0.5) * room_w * 0.45, cy + 0.68, -1.8),
				Vector3(room_w * 0.32, 0.08, 0.70), WOOD)


static func _room(
	parent: Node3D, body: StaticBody3D, prefix: String, cx: float, cy: float,
	room_w: float, theme: String
) -> void:
	_box(parent, "%s_Floor" % prefix, Vector3(cx, cy + 0.10, ROOM_Z),
		Vector3(room_w - 0.10, 0.12, ROOM_DEPTH), CONCRETE)
	_box(parent, "%s_Ceiling" % prefix, Vector3(cx, cy + WALL_H - 0.04, ROOM_Z),
		Vector3(room_w - 0.10, 0.08, ROOM_DEPTH), WHITE)
	_box(parent, "%s_Rear" % prefix, Vector3(cx, cy + WALL_H * 0.5, -6.0),
		Vector3(room_w, WALL_H, WALL_T), CREAM, body, true)
	_window(parent, Vector3(cx, cy + 1.95, -6.14), room_w * 0.62, 1.35)
	var d1: float = cx - room_w * 0.25
	var d2: float = cx + room_w * 0.25
	var left: float = cx - room_w * 0.5
	var right: float = cx + room_w * 0.5
	var spans: Array[Vector2] = [
		Vector2(left, d1 - DOOR_W * 0.5),
		Vector2(d1 + DOOR_W * 0.5, d2 - DOOR_W * 0.5),
		Vector2(d2 + DOOR_W * 0.5, right),
	]
	for i: int in spans.size():
		var span: Vector2 = spans[i]
		var w: float = span.y - span.x
		if w <= 0.02:
			continue
		var px: float = (span.x + span.y) * 0.5
		_box(parent, "%s_Pier_%d" % [prefix, i], Vector3(px, cy + WALL_H * 0.5, FRONT_Z),
			Vector3(w, WALL_H, WALL_T), CREAM, body, true)
		if w > 0.75:
			_window(parent, Vector3(px, cy + 1.95, FRONT_Z + 0.15), w * 0.82, 1.40)
	for i: int in 2:
		var dx: float = d1 if i == 0 else d2
		_box(parent, "%s_Lintel_%d" % [prefix, i],
			Vector3(dx, cy + (DOOR_H + WALL_H) * 0.5, FRONT_Z),
			Vector3(DOOR_W, WALL_H - DOOR_H, WALL_T), CREAM, body, true)
		_box(parent, "%s_Door_%d" % [prefix, i],
			Vector3(dx, cy + DOOR_H * 0.5, FRONT_Z + 0.14),
			Vector3(DOOR_W - 0.06, DOOR_H, 0.08), DOOR_GREEN)
	_furniture(parent, prefix, cx, cy, room_w, theme)


static func _roof(parent: Node3D, roof_name: String, width: float, floors: int) -> void:
	# Philippine elementary school gable roof: two clearly sloping planes meeting at a
	# raised ridge along the building length (local X), with triangular gable ends.
	# All dimensions derived from the building footprint so the roof fully covers walls,
	# corridor and canopy without looking flat.
	var half_span: float = 6.80  # eave-to-ridge half depth in local Z, covers rear wall to front canopy
	var overhang_x: float = 0.55
	var roof_hw: float = width * 0.5 + overhang_x
	var eave_y: float = float(floors) * FLOOR_H - 0.05  # just above top-floor canopy
	var pitch_deg: float = 26.0
	var rise: float = half_span * tan(deg_to_rad(pitch_deg))
	var ridge_y: float = eave_y + rise
	var ridge_z: float = 0.0
	var roof_thick: float = 0.18

	# Two sloping roof planes as exact quads (top + bottom faces for solid look).
	# Quads are wound CCW as seen from outside so lighting normals face outward.
	var eave_l: float = ridge_z - half_span
	var eave_r: float = ridge_z + half_span
	var top_l: Array[Vector3] = [
		Vector3(-roof_hw, ridge_y, ridge_z),
		Vector3(roof_hw, ridge_y, ridge_z),
		Vector3(roof_hw, eave_y, eave_l),
		Vector3(-roof_hw, eave_y, eave_l),
	]
	var top_r: Array[Vector3] = [
		Vector3(-roof_hw, eave_y, eave_r),
		Vector3(roof_hw, eave_y, eave_r),
		Vector3(roof_hw, ridge_y, ridge_z),
		Vector3(-roof_hw, ridge_y, ridge_z),
	]
	_roof_slope(parent, "%s_Slope_L" % roof_name, top_l, roof_thick, ROOF_GREEN)
	_roof_slope(parent, "%s_Slope_R" % roof_name, top_r, roof_thick, ROOF_GREEN)

	# Ridge cap along full building length.
	_box(parent, "%s_Ridge" % roof_name, Vector3(0.0, ridge_y + 0.06, ridge_z),
		Vector3(roof_hw * 2.0 + 0.10, 0.20, 0.38), DOOR_GREEN)

	# Fascia boards at eaves.
	for side in [-1.0, 1.0]:
		var ez: float = eave_l if side < 0.0 else eave_r
		_box(parent, "%s_Fascia_%d" % [roof_name, int(side)],
			Vector3(0.0, eave_y - 0.08, ez + side * 0.06),
			Vector3(roof_hw * 2.0, 0.22, 0.14), DOOR_GREEN)

	# Triangular gable ends at both X ends, filling the full roof profile.
	for end_side in [-1.0, 1.0]:
		var ex: float = end_side * roof_hw
		_gable_end(parent, "%s_Gable_%d" % [roof_name, int(end_side)],
			ex, eave_y, ridge_y, eave_l, eave_r, ridge_z, ROOF_GREEN)
		# Gable fascia/trim along the two sloping edges for a clean school-roof outline.
		_gable_trim(parent, "%s_GableTrim_%d" % [roof_name, int(end_side)],
			ex, eave_y, ridge_y, eave_l, eave_r, ridge_z, DOOR_GREEN)


static func _roof_slope(parent: Node3D, sname: String, quad: Array[Vector3], thick: float, color: Color) -> void:
	# quad: 4 vertices in CCW order as seen from outside. Godot's Plane(a,b,c).normal
	# returns the CW/inward normal for that ordering, so negate it for outward.
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = sname
	mi.material_override = _mat(color)
	var inward: Vector3 = Plane(quad[0], quad[1], quad[2]).normal
	var outward: Vector3 = -inward
	# Offset bottom face inward by thickness.
	var b: Array[Vector3] = []
	for v: Vector3 in quad:
		b.append(v + inward * thick)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var tangents := PackedFloat32Array()
	# Top face (outside)
	_add_quad(verts, norms, uvs, idx, tangents, quad[0], quad[1], quad[2], quad[3], outward)
	# Bottom face (inside)
	_add_quad(verts, norms, uvs, idx, tangents, b[3], b[2], b[1], b[0], inward)
	# Eave edge
	_add_quad(verts, norms, uvs, idx, tangents, b[0], b[1], quad[1], quad[0], (quad[1] - quad[0]).cross(quad[0] - b[0]).normalized())
	# Ridge edge
	_add_quad(verts, norms, uvs, idx, tangents, b[2], b[3], quad[3], quad[2], (quad[3] - quad[2]).cross(quad[2] - b[2]).normalized())
	# Side edges intentionally omitted - triangular gable meshes cap both ends.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh
	parent.add_child(mi)


static func _tangent4(n: Vector3) -> Array[float]:
	var t: Vector3 = n.cross(Vector3.UP)
	if t.length_squared() < 0.001:
		t = n.cross(Vector3.RIGHT)
	t = t.normalized()
	return [t.x, t.y, t.z, 1.0]


static func _add_quad(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array, tangents: PackedFloat32Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	var base: int = verts.size()
	var quad_uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	var pts: Array[Vector3] = [a, b, c, a, c, d]
	var t4: Array[float] = _tangent4(n)
	for i: int in pts.size():
		verts.append(pts[i])
		norms.append(n)
		uvs.append(quad_uvs[i])
		idx.append(base + i)
		for f: float in t4:
			tangents.append(f)


static func _gable_end(parent: Node3D, gname: String, end_x: float, eave_y: float, ridge_y: float, eave_l: float, eave_r: float, ridge_z: float, color: Color) -> void:
	# Solid triangular gable wall filling the full end profile of the roof.
	# Thin in X so it sits at the roof end plane without z-fighting into roof slopes.
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = gname
	mi.material_override = _mat(color)
	var t: float = 0.06
	var x0: float = end_x - signf(end_x) * t
	var x1: float = end_x + signf(end_x) * t
	# If end_x is exactly on one side, make a thin slab centered around it.
	if absf(end_x) < 0.001:
		x0 = -t
		x1 = t
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var tangents := PackedFloat32Array()
	var p0 := Vector3(x0, eave_y, eave_l)
	var p1 := Vector3(x0, eave_y, eave_r)
	var p2 := Vector3(x0, ridge_y, ridge_z)
	var q0 := Vector3(x1, eave_y, eave_l)
	var q1 := Vector3(x1, eave_y, eave_r)
	var q2 := Vector3(x1, ridge_y, ridge_z)
	var s: float = signf(end_x)
	if s == 0.0:
		s = 1.0
	var out_n: Vector3 = Vector3(s, 0.0, 0.0)
	# Outer face (at x1 for +X end, at x1 for -X end which is more negative - both are the "outer" side)
	# Inner face at x0, outer at x1 relative to the end_x direction.
	if s > 0.0:
		_add_tri(verts, norms, uvs, idx, tangents, p0, p1, p2, -out_n)  # inner
		_add_tri(verts, norms, uvs, idx, tangents, q0, q2, q1, out_n)   # outer, wound for +X
	else:
		_add_tri(verts, norms, uvs, idx, tangents, p0, p2, p1, -out_n)  # inner, wound for +X (faces center)
		_add_tri(verts, norms, uvs, idx, tangents, q0, q1, q2, out_n)   # outer, wound for -X
	# Bottom edge
	_add_quad(verts, norms, uvs, idx, tangents, p0, q0, q1, p1, Vector3.DOWN)
	# Slope edges (normals computed from geometry for correctness on both ends)
	var nl: Vector3 = (p2 - p0).cross(q0 - p0).normalized()
	var nr: Vector3 = (q1 - p1).cross(p2 - p1).normalized()
	if nl.length_squared() < 0.0001:
		nl = Vector3(0, 1, -1).normalized()
	if nr.length_squared() < 0.0001:
		nr = Vector3(0, 1, 1).normalized()
	_add_quad(verts, norms, uvs, idx, tangents, p0, p2, q2, q0, nl)
	_add_quad(verts, norms, uvs, idx, tangents, p2, p1, q1, q2, nr)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh
	parent.add_child(mi)


static func _add_tri(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array, tangents: PackedFloat32Array, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var base: int = verts.size()
	var tri_uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)]
	var pts: Array[Vector3] = [a, b, c]
	var t4: Array[float] = _tangent4(n)
	for i: int in pts.size():
		verts.append(pts[i])
		norms.append(n)
		uvs.append(tri_uvs[i])
		idx.append(base + i)
		for f: float in t4:
			tangents.append(f)


static func _gable_trim(parent: Node3D, tname: String, end_x: float, eave_y: float, ridge_y: float, eave_l: float, eave_r: float, ridge_z: float, color: Color) -> void:
	# Thin trim boards along the two sloping gable edges for a readable roof silhouette.
	var out_x: float = end_x + signf(end_x) * 0.08
	for side in [-1.0, 1.0]:
		var ez: float = eave_l if side < 0.0 else eave_r
		var p_eave := Vector3(out_x, eave_y, ez)
		var p_ridge := Vector3(out_x, ridge_y, ridge_z)
		var mid: Vector3 = (p_eave + p_ridge) * 0.5
		var length: float = p_eave.distance_to(p_ridge)
		var angle: float = atan2(ridge_y - eave_y, absf(ridge_z - ez))
		var trim: MeshInstance3D = _box(parent, "%s_%d" % [tname, int(side)],
			mid, Vector3(0.10, 0.18, length + 0.10), color)
		trim.rotation.x = side * angle


static func _stair_bay(parent: Node3D, body: StaticBody3D, total_w: float, floor_y: float, side: int) -> void:
	# DPWH/DepEd-inspired end stair bay: two straight parallel flights running perpendicular
	# to the corridor, a rear landing that turns the flight 180 degrees, and an upper landing
	# that overlaps the corridor floor at exactly the same elevation.
	var pfx: String = "Stair" if side < 0 else "Stair2"
	var s: float = float(side)
	# Relocated as one coordinated assembly with its own physics body: mesh + collision move together.
	const STAIR_OUTWARD_OFFSET: float = 1.75
	var stair_root: Node3D = Node3D.new()
	stair_root.name = pfx + "_Staircase"
	parent.add_child(stair_root)
	var stair_body: StaticBody3D = StaticBody3D.new()
	stair_body.name = pfx + "_StairBody"
	stair_root.add_child(stair_body)
	parent = stair_root
	body = stair_body
	# Rear/outer offset + small outward refinement; upper landing still meets the corridor.
	# Longitudinal corner correction + meaningful outward move. local +X -> world -Z,
	# local +Z -> world -X; local -Z -> world +X. total_z = -3.25 clears the first-floor path.
	stair_root.position = Vector3(s * 0.05, 0.0, -1.50 - STAIR_OUTWARD_OFFSET)
	var bay_w: float = 3.00
	var flight_w: float = 1.20
	var bay_cx: float = s * (total_w * 0.5 + bay_w * 0.5)
	var outer_x: float = bay_cx + s * 0.70
	var inner_x: float = bay_cx - s * 0.70
	var risers: int = 12
	var rise: float = floor_y * 0.5        # 1.80 m per flight
	var run: float = 3.60                   # flight 1: 12 x 0.30 m tread
	var z0: float = 5.00                    # ground approach end
	var z1: float = z0 - run                # rear turn end
	var z_top: float = z0                   # second flight top, inside the existing upper landing
	var run2: float = z_top - z1            # flight 2: 3.60 m, same as flight 1
	var tread_d: float = run / float(risers)
	var tread_d2: float = run2 / float(risers)
	var slope: float = atan2(rise, run)     # 26.565 degrees, both flights
	var slope2: float = atan2(rise, run2)   # identical slope
	var rail_len: float = sqrt(run * run + rise * rise)          # exact flight endpoints
	var rail_len2: float = sqrt(run2 * run2 + rise * rise)        # exact flight endpoints
	var ramp_len: float = rail_len + 0.30                        # collision overlap
	var ramp_len2: float = rail_len2 + 0.30
	var run_half_rise: float = run * 0.5 * tan(slope)
	var run2_half_rise: float = run2 * 0.5 * tan(slope2)
	var half_t: float = 0.05 * cos(slope)
	var half_t2: float = 0.05 * cos(slope2)
	var land_z: float = z1 - 0.70           # intermediate landing centre
	var upper_top: float = floor_y + 0.12   # matches corridor collision top

	# A. Ground entrance platform, sized to the flight width + a small lip (not a full-width slab).
	_box(parent, "%s_GroundPlatform" % pfx, Vector3(bay_cx, 0.05, z0 + 0.50),
		Vector3(flight_w + 0.40, 0.10, 1.60), CONCRETE, body, true)

	# B. First flight: ground up to the rear landing, solid stepped mass with visible risers.
	for i: int in risers:
		var t: float = (float(i) + 0.5) / float(risers)
		var h: float = t * rise
		var z: float = z0 - t * run
		_box(parent, "%s_F1_Step_%d" % [pfx, i], Vector3(outer_x, h * 0.5, z),
			Vector3(flight_w, h + 0.06, tread_d - 0.02), WHITE)
	# Continuous walkable collision surface, rotated around X (flight runs along local Z).
	var r1: MeshInstance3D = _box(parent, "%s_F1_Ramp" % pfx,
		Vector3(outer_x, rise - run_half_rise - half_t, (z0 + z1) * 0.5),
		Vector3(flight_w, 0.10, ramp_len), CONCRETE, body, true, Vector3(slope, 0.0, 0.0))
	r1.visible = false

	# C. Intermediate horizontal landing (the 180-degree turn).
	_box(parent, "%s_MidLanding" % pfx, Vector3(bay_cx, rise - 0.06, land_z),
		Vector3(bay_w, 0.12, 1.40), CONCRETE, body, true)

	# D. Second flight: rear landing back toward the corridor on the parallel line.
	for i: int in risers:
		var t: float = (float(i) + 0.5) / float(risers)
		var h: float = rise + t * rise
		var z: float = z1 + t * run2
		_box(parent, "%s_F2_Step_%d" % [pfx, i], Vector3(inner_x, h * 0.5, z),
			Vector3(flight_w, h + 0.06, tread_d2 - 0.02), WHITE)
	var r2: MeshInstance3D = _box(parent, "%s_F2_Ramp" % pfx,
		Vector3(inner_x, upper_top - run2_half_rise - half_t2, (z1 + z_top) * 0.5),
		Vector3(flight_w, 0.10, ramp_len2), CONCRETE, body, true, Vector3(-slope2, 0.0, 0.0))
	r2.visible = false

	# E/F. Upper landing begins exactly at the ramp top (z=5.0) and overlaps the corridor.
	# Widened to a usable 2.40 m x 2.40 m, matching the depth/apron of a school stair bay.
	var top_z: float = z_top + 1.20
	_box(parent, "%s_TopLanding" % pfx, Vector3(bay_cx, upper_top - 0.06, top_z),
		Vector3(flight_w + 1.20, 0.12, 2.40), CONCRETE, body, true)
	# Small flush bridge to the corridor slab; not an extra platform.
	_box(parent, "%s_CorridorBridge" % pfx, Vector3(inner_x - s * 0.50, upper_top - 0.06, z_top + 0.50),
		Vector3(0.70, 0.12, 1.00), CONCRETE, body, true)

	# G. Handrails calculated from the real flight endpoints, plus balusters and landing guards.
	var rail_x1: float = outer_x + s * 0.72
	var rail_x2: float = inner_x + s * 0.72   # original accepted side (divider edge of flight 2)
	var f1_rail_z0: float = z1                # exact lower flight boundary
	_box(parent, "%s_F1_Handrail" % pfx,
		Vector3(rail_x1, rise * 0.5 + 1.05, (z0 + z1) * 0.5),
		Vector3(0.08, 0.08, rail_len), RAIL_GREEN, null, false, Vector3(slope, 0.0, 0.0))
	_box(parent, "%s_F2_Handrail" % pfx,
		Vector3(rail_x2, rise + rise * 0.5 + 1.05, (z1 + z_top) * 0.5),
		Vector3(0.08, 0.08, rail_len2), RAIL_GREEN, null, false, Vector3(-slope2, 0.0, 0.0))
	for i: int in 4:
		var t: float = 0.15 + float(i) * 0.2333
		_box(parent, "%s_F1_Baluster_%d" % [pfx, i],
			Vector3(rail_x1, t * rise + 0.525, z0 - t * run),
			Vector3(0.06, 1.05, 0.06), RAIL_GREEN)
		_box(parent, "%s_F2_Baluster_%d" % [pfx, i],
			Vector3(rail_x2, rise + t * rise + 0.525, z1 + t * run2),
			Vector3(0.06, 1.05, 0.06), RAIL_GREEN)
	# Landing guards: rear edges and exposed outer side, connected to the flight rails.
	var mid_guard_z: float = land_z - 0.70
	var top_guard_z: float = top_z + 1.20
	_box(parent, "%s_MidGuard" % pfx, Vector3(bay_cx, rise + 1.05, mid_guard_z),
		Vector3(bay_w, 0.08, 0.08), RAIL_GREEN, body, true)
	_box(parent, "%s_MidSideGuard" % pfx,
		Vector3(rail_x1, rise + 1.05, (mid_guard_z + f1_rail_z0) * 0.5),
		Vector3(0.08, 0.08, f1_rail_z0 - mid_guard_z), RAIL_GREEN)
	# Flight 2 handrail terminates at the landing edge; no extra horizontal rail is added.
	_box(parent, "%s_TopGuard" % pfx, Vector3(bay_cx, upper_top + 1.05, top_guard_z),
		Vector3(flight_w + 1.20, 0.08, 0.08), RAIL_GREEN, body, true)
	# Flight 2's handrail ends at the landing edge; no side guard continues across the landing.


static func _building(
	world: Node3D, prefix: String, centre: Vector3, yaw: float,
	names: Array[String], themes: Array[String], floors: int, room_w: float
) -> void:
	var wrapper: Node3D = Node3D.new()
	wrapper.name = "%s_Building" % prefix
	wrapper.position = centre
	wrapper.rotation.y = yaw
	world.add_child(wrapper)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "%sBody" % prefix
	wrapper.add_child(body)
	var count: int = names.size()
	var total_w: float = float(count) * room_w
	for i: int in range(1, count):
		var px: float = -total_w * 0.5 + room_w * float(i)
		_box(wrapper, "%s_Partition_%d" % [prefix, i],
			Vector3(px, WALL_H * 0.5 * float(floors), -2.0),
			Vector3(0.20, WALL_H * float(floors), 8.2), CREAM, body, true)
	for side: float in [-1.0, 1.0]:
		_box(wrapper, "%s_EndWall_%d" % [prefix, int(side)],
			Vector3(side * total_w * 0.5, WALL_H * 0.5 * float(floors), -2.0),
			Vector3(WALL_T, WALL_H * float(floors), 8.2), CREAM, body, true)
	for floor: int in floors:
		var fy: float = float(floor) * FLOOR_H
		if floor > 0:
			# Upper slab is solid across the classroom/corridor block. Stair bays sit outside
			# this slab in X, so there is no slab over a climber's head.
			_box(wrapper, "%s_UpperSlab_%d" % [prefix, floor], Vector3(0.0, fy, -0.5),
				Vector3(total_w, 0.22, 12.6), CONCRETE, body, true)
		for i: int in count:
			var cx: float = -total_w * 0.5 + room_w * (float(i) + 0.5)
			var room_name: String = "%s_%d_F%d" % [prefix, i, floor]
			_room(wrapper, body, room_name, cx, fy, room_w, themes[i])
			var label: String = names[i] if floors == 1 else "%s / F%d" % [names[i], floor + 1]
			_sign(wrapper, label, Vector3(cx, fy + 2.85, FRONT_Z + 0.18), room_w * 0.82, 0.46)
		var corridor_extra: float = 1.00 if floor > 0 else 0.0
		var corridor_shift: float = corridor_extra * 0.5
		var stair_overlap: float = 1.00 if floor > 0 else 0.0
		_box(wrapper, "%s_Corridor_%d" % [prefix, floor],
			Vector3(0.0, fy + 0.06, CORRIDOR_Z - corridor_shift),
			Vector3(total_w + stair_overlap, 0.12, 3.0 + corridor_extra), CONCRETE)
		if floor > 0:
			# Continuous upper corridor collision; each end stair landing overlaps it in X/Z.
			# Collision-only extension under the end landings; the visible corridor is unchanged.
			var corridor_col: MeshInstance3D = _box(wrapper, "%s_CorridorCollision_%d" % [prefix, floor],
				Vector3(0.0, fy + 0.06, 4.10 - 0.50), Vector3(total_w + 1.00, 0.12, 4.80),
				CONCRETE, body, true)
			corridor_col.visible = false
		for i: int in range(count + 1):
			# End columns are omitted on two-storey blocks: they would stand at the threshold
			# between the end stair landing and the continuous upper corridor.
			if floors > 1 and (i == 0 or i == count):
				continue
			var px: float = -total_w * 0.5 + room_w * float(i)
			_box(wrapper, "%s_Column_%d_%d" % [prefix, floor, i],
				Vector3(px, fy + WALL_H * 0.5, 5.05), Vector3(0.35, WALL_H, 0.35), CONCRETE, body, true)
		_box(wrapper, "%s_Canopy_%d" % [prefix, floor], Vector3(0.0, fy + WALL_H + 0.10, CORRIDOR_Z),
			Vector3(total_w + 0.80, 0.18, 3.40), ROOF_GREEN)
		if floor == floors - 1 and floors > 1:
			# Stop the corridor rail short of the two end stair landings so it never crosses
			# an exit. The visible corridor slab itself is unchanged.
			var rail_w: float = total_w - 0.90
			_box(wrapper, "%s_RailTop_%d" % [prefix, floor], Vector3(0.0, fy + 1.15, 5.15),
				Vector3(rail_w, 0.10, 0.10), RAIL_GREEN)
			_box(wrapper, "%s_RailMid_%d" % [prefix, floor], Vector3(0.0, fy + 0.60, 5.15),
				Vector3(rail_w, 0.08, 0.08), RAIL_GREEN)
			for i: int in count * 2 + 1:
				# Posts follow the shortened rail, including clean terminal posts at the openings.
				var px: float = -rail_w * 0.5 + float(i) * rail_w / float(count * 2)
				_box(wrapper, "%s_RailPost_%d" % [prefix, i],
					Vector3(px, fy + 0.60, 5.15), Vector3(0.09, 1.20, 0.09), RAIL_GREEN)
	_roof(wrapper, "%s_Roof" % prefix, total_w, floors)
	if floors > 1:
		_stair_bay(wrapper, body, total_w, FLOOR_H, -1)
		_stair_bay(wrapper, body, total_w, FLOOR_H, 1)


static func build(world: Node) -> void:
	if world.get_node_or_null("SchoolCampus") != null:
		return
	var root: Node3D = Node3D.new()
	root.name = "SchoolCampus"
	world.add_child(root)
	_build_grounds(root)
	_build_buildings(root)
	_build_amenities(root)
	_build_landscaping(root)


static func _build_grounds(root: Node3D) -> void:
	# Gate and south approach
	_box(root, "MainGateWalk", Vector3(25.0, 0.035, -127.0), Vector3(14.0, 0.07, 3.0), CONCRETE)
	# Central playground: clear open grass between the two columns.
	# D east edge ~17.7, A west edge ~32.5 => clear ~14.8m wide. Depth spans front to back buildings.
	_box(root, "CentralPlayground", Vector3(25.1, 0.020, -145.0), Vector3(14.8, 0.04, 24.0), GRASS_PLAY)
	# Simple playground markings (child-friendly, not cluttered).
	_box(root, "PlayLine_NS", Vector3(25.1, 0.045, -145.0), Vector3(0.20, 0.01, 18.0), WHITE)
	_box(root, "PlayLine_EW", Vector3(25.1, 0.045, -145.0), Vector3(12.0, 0.01, 0.20), WHITE)
	_box(root, "Hopscotch_1", Vector3(22.5, 0.045, -139.0), Vector3(1.2, 0.01, 0.12), WHITE)
	_box(root, "Hopscotch_2", Vector3(22.5, 0.045, -140.5), Vector3(1.2, 0.01, 0.12), WHITE)
	_box(root, "Hopscotch_3", Vector3(22.5, 0.045, -142.0), Vector3(1.2, 0.01, 0.12), WHITE)
	# Perimeter walkways around playground (not occupying center).
	_box(root, "Walk_South", Vector3(25.1, 0.045, -131.5), Vector3(14.8, 0.09, 3.0), CONCRETE)
	_box(root, "Walk_North", Vector3(25.1, 0.045, -158.5), Vector3(14.8, 0.09, 3.0), CONCRETE)
	_box(root, "Walk_West", Vector3(18.4, 0.045, -145.0), Vector3(2.6, 0.09, 30.0), CONCRETE)
	_box(root, "Walk_East", Vector3(31.8, 0.045, -145.0), Vector3(2.6, 0.09, 30.0), CONCRETE)
	# Gate
	for x: float in [21.5, 28.7]:
		_box(root, "GatePost", Vector3(x, 1.50, -126.0), Vector3(0.50, 3.00, 0.50), CONCRETE)
	_box(root, "GateBeam", Vector3(25.1, 3.05, -126.0), Vector3(7.7, 0.30, 0.40), DOOR_GREEN)
	_sign(root, "MAGLAMBING INTEGRATED SCHOOL", Vector3(25.1, 3.55, -125.75), 5.8, 0.70)


static func _build_buildings(root: Node3D) -> void:
	# West column: corridor faces +X (toward playground).
	_building(root, "D", Vector3(12.5, 0.0, -141.0), PI * 0.5,
		["PRINCIPAL", "FACULTY ROOM", "CLINIC", "GUIDANCE / RECORDS", "CANTEEN"],
		["office", "faculty", "clinic", "guidance", "canteen"], 1, 5.5)
	_building(root, "C", Vector3(12.5, 0.0, -175.0), PI * 0.5,
		["LIBRARY", "COMPUTER LAB", "SCIENCE ROOM", "READING ROOM"],
		["library", "computer", "science", "reading"], 1, 7.0)
	# East column: A restored to previous -90° orientation (staircase side) then moved east (backward) for playground space.
	_building(root, "A", Vector3(38.0, 0.0, -143.0), -PI * 0.5,
		["GRADE 1", "GRADE 2", "GRADE 3"],
		["class", "class", "class"], 2, 7.0)
	_building(root, "B", Vector3(38.5, 0.0, -175.0), PI * 0.5,
		["CLASSROOM 1", "CLASSROOM 2", "CLASSROOM 3", "CLASSROOM 4"],
		["class", "class", "class", "class"], 1, 7.0)


static func _build_amenities(root: Node3D) -> void:
	# Flag/courtyard near gate, south of playground.
	var base: Vector3 = Vector3(25.1, 0.0, -129.5)
	_box(root, "FlagFooting", base + Vector3(0.0, 0.10, 0.0), Vector3(0.60, 0.20, 0.60), CONCRETE)
	_box(root, "FlagPole", base + Vector3(0.0, 2.70, 0.0), Vector3(0.12, 5.40, 0.12), WHITE)
	_box(root, "FlagCloth", base + Vector3(0.45, 4.70, 0.0), Vector3(0.90, 0.60, 0.05), ROOF_GREEN)
	# Benches at playground perimeter (outside clear play area).
	for z: float in [-136.0, -154.0]:
		_box(root, "Bench_W_%d" % int(z), Vector3(19.2, 0.45, z), Vector3(1.6, 0.12, 0.50), WOOD)
		_box(root, "Bench_E_%d" % int(z), Vector3(31.0, 0.45, z), Vector3(1.6, 0.12, 0.50), WOOD)
	# Accessible ramp at gate
	var ramp: MeshInstance3D = _box(root, "AccessibleRamp", Vector3(25.1, 0.22, -128.6),
		Vector3(1.60, 0.10, 2.80), CONCRETE)
	ramp.rotation.x = -0.045
	_box(root, "RampRail_L", Vector3(24.25, 0.70, -128.6), Vector3(0.08, 0.08, 2.8), RAIL_GREEN)
	_box(root, "RampRail_R", Vector3(25.95, 0.70, -128.6), Vector3(0.08, 0.08, 2.8), RAIL_GREEN)
	# Toilets and handwashing: site facility at north walkway, outside playground.
	_box(root, "ToiletBlock", Vector3(25.1, 1.30, -160.5), Vector3(4.0, 2.60, 3.0), CREAM)
	_sign(root, "TOILETS", Vector3(25.1, 2.20, -158.95), 2.4, 0.50)
	_box(root, "HandwashBasin", Vector3(23.0, 0.55, -159.0), Vector3(1.80, 0.20, 0.55), CONCRETE)
	_box(root, "HandwashTap", Vector3(23.0, 0.82, -159.2), Vector3(0.10, 0.30, 0.10), CREAM_DARK)
	_sign(root, "WASH", Vector3(23.0, 1.25, -159.0), 1.20, 0.38)
	# Waste bins at perimeter
	for z: float in [-136.0, -154.0]:
		_box(root, "WasteBin", Vector3(19.8, 0.35, z + 1.5), Vector3(0.45, 0.70, 0.45), DOOR_GREEN)


static func _build_landscaping(root: Node3D) -> void:
	# Trees outside playground and outside building clearances.
	var spots: Array[Dictionary] = [
		{"key": "tree_common_1", "pos": Vector3(8.0, 0.0, -162.0), "scale": 0.95},
		{"key": "tree_common_1", "pos": Vector3(42.5, 0.0, -162.0), "scale": 0.95},
		{"key": "tree_common_1", "pos": Vector3(25.1, 0.0, -164.0), "scale": 0.85},
		{"key": "flower_group", "pos": Vector3(20.5, 0.0, -129.0), "scale": 0.55},
		{"key": "flower_group", "pos": Vector3(29.7, 0.0, -129.0), "scale": 0.55},
	]
	for entry: Dictionary in spots:
		var spot: Vector3 = entry["pos"] as Vector3
		if not building_clear(spot, 2.0):
			continue
		# Keep trees out of central playground clear area.
		if spot.x > 18.0 and spot.x < 32.2 and spot.z > -157.5 and spot.z < -133.0:
			continue
		var instance: Node3D = ModelLibrary.nature(str(entry["key"])).instantiate() as Node3D
		if instance == null:
			continue
		instance.position = spot
		instance.scale = Vector3.ONE * float(entry["scale"])
		root.add_child(instance)
