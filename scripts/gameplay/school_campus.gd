class_name SchoolCampus
extends RefCounted
## MAGLAMBING INTEGRATED SCHOOL - production Day-8 campus (layout-redesign pass).
##
## Master plan: four separate buildings around a central playground.
##   West column  (facing +X, corridor toward playground): D admin front, C LRC back.
##   East column  (facing -X, corridor toward playground): A academic front, B 4-class front.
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
const GRASS_PLAY := Color(0.37, 0.57, 0.30)
const GRASS_PLAY_DEEP := Color(0.30, 0.52, 0.26)
const GRASS_PLAY_LIGHT := Color(0.43, 0.61, 0.33)
## DepEd Foam Green (Pantone 14-0115 TPX family) for the metal roofing. The value
## is one step deeper than the raw swatch: the village's bright sky ambient plus
## filmic tonemap lifted the pale reference to mint-white when rendered.
const FOAM_GREEN: Color = Color("93b890")
const FOAM_GREEN_DARK: Color = Color("6f9070")
## Trapezoidal long-span rib height. The 55 mm exaggerated test changed 28.7% of
## the frame; 40 mm is the final realistic profile and is re-measured below.
const ROOF_RIB_H: float = 0.040

const WALL_H: float = 3.30
const WALL_T: float = 0.25
const FLOOR_H: float = 3.60
const DOOR_W: float = 0.90
const DOOR_H: float = 2.10
const ROOM_DEPTH: float = 8.00
const ROOM_Z: float = -2.00
const FRONT_Z: float = 2.00
const CORRIDOR_Z: float = 3.70

## Learner furniture, DepEd-inspired reference dimensions (metres).
const DESK_TOP_H: float = 0.67
const DESK_LENGTH: float = 0.60
const DESK_WIDTH: float = 0.40
const CHAIR_SEAT_H: float = 0.39
const CHAIR_SEAT_W: float = 0.37
const CHAIR_SEAT_D: float = 0.38
const CHAIR_BACK_H: float = 0.70
const CHAIR_BACK_W: float = 0.41
const TEACHER_DESK_H: float = 0.75
const TEACHER_DESK_L: float = 1.20
const TEACHER_DESK_W: float = 0.60
const FURNITURE_BEECH: Color = Color("ba7c45")
const FURNITURE_TAN: Color = Color("cda788")
const FURNITURE_STEEL: Color = Color(0.10, 0.10, 0.11)

## Clearance boxes include corridors, canopies, stairs and 2m margin.
## D/C at centre x 12.5 yaw 90: world x 6.5..17.9. A/B at centre x ~38 yaw -90: world x 32.5..43.9.
const BUILDING_CLEARANCES: Array[AABB] = [
	AABB(Vector3(4.5, -1.0, -159.0), Vector3(15.5, 14.0, 32.0)),   # D
	AABB(Vector3(4.5, -1.0, -192.0), Vector3(15.5, 14.0, 34.0)),   # C
	AABB(Vector3(30.5, -1.0, -158.0), Vector3(16.0, 16.0, 30.0)),  # A + end stair bays
	AABB(Vector3(30.5, -1.0, -192.0), Vector3(15.5, 14.0, 34.0)),  # B
	AABB(Vector3(18.0, -1.0, -133.0), Vector3(14.0, 14.0, 12.0)),  # gate/arrival
]

static var _unit_box: BoxMesh = null
static var _materials: Dictionary = {}
static var _furniture_materials: Dictionary = {}
static var _slab_meshes: Dictionary = {}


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
	# Duplicated: flat_material is shared across builders, and the cull change is this
	# campus's own variant.
	var material: StandardMaterial3D = WorldBuildingKit.flat_material(color).duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material


static func _box(
	parent: Node3D, name: String, centre: Vector3, size: Vector3,
	color: Color, body: StaticBody3D = null, collide: bool = false, rot: Vector3 = Vector3.ZERO,
	material: Material = null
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
	mesh.material_override = material if material != null else _mat(color)
	parent.add_child(mesh)
	if collide and body != null:
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.name = name + "_Col"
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


## Translucent glass. Only the fixed transom uses real alpha: the jalousie blades
## stay opaque so hundreds of them still batch in the GL Compatibility renderer.
static func _glass_material(color: Color, alpha: float) -> StandardMaterial3D:
	var key: String = "glass|%s|%.2f" % [color.to_html(false), alpha]
	if _furniture_materials.has(key):
		return _furniture_materials[key] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.10
	material.metallic = 0.05
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_furniture_materials[key] = material
	return material


## A complete classroom window assembly: four-sided deep-green metal frame, a
## projecting sill, a fixed upper transom and individually modelled jalousie
## glass blades. The assembly lies in local XY with its depth along Z; `yaw`
## turns it onto an end wall. Returns the assembly root.
static func _window(
	parent: Node3D, window_name: String, centre: Vector3,
	width: float, height: float, yaw: float = 0.0, sections: int = 1
) -> Node3D:
	var frame_mat: StandardMaterial3D = _furniture_material(DOOR_GREEN, 0.55, 0.15)
	var frame_dark: StandardMaterial3D = _furniture_material(DOOR_GREEN.darkened(0.18), 0.58, 0.12)
	var glass_mat: StandardMaterial3D = _furniture_material(Color(0.52, 0.74, 0.75), 0.14, 0.05)
	var transom_mat: StandardMaterial3D = _glass_material(Color(0.52, 0.74, 0.75), 0.55)
	var sill_mat: StandardMaterial3D = _furniture_material(Color(0.86, 0.84, 0.78), 0.80)
	var root: Node3D = Node3D.new()
	root.name = window_name
	root.position = centre
	root.rotation.y = yaw
	parent.add_child(root)
	var depth: float = 0.10
	var rail: float = 0.055
	var hw: float = width * 0.5
	var hh: float = height * 0.5
	# A. Four-sided frame: long rails first, so the corners read as butt joints.
	_fbox(root, "FrameTop", Vector3(0.0, hh - rail * 0.5, 0.0), Vector3(width, rail, depth), frame_mat)
	_fbox(root, "FrameBottom", Vector3(0.0, -hh + rail * 0.5, 0.0), Vector3(width, rail, depth), frame_mat)
	_fbox(root, "FrameLeft", Vector3(-hw + rail * 0.5, 0.0, 0.0),
		Vector3(rail, height - rail * 2.0, depth), frame_mat)
	_fbox(root, "FrameRight", Vector3(hw - rail * 0.5, 0.0, 0.0),
		Vector3(rail, height - rail * 2.0, depth), frame_mat)
	# D. Projecting sill under the frame.
	_fbox(root, "Sill", Vector3(0.0, -hh - 0.02, 0.025),
		Vector3(width, 0.04, depth + 0.10), sill_mat)
	# C. Fixed upper transom, 0.30 m where the window is tall enough.
	var transom_h: float = minf(0.30, height * 0.30)
	var transom_y: float = hh - rail - transom_h * 0.5
	_fbox(root, "TransomGlass", Vector3(0.0, transom_y, 0.0),
		Vector3(width - rail * 2.0, transom_h, 0.012), transom_mat)
	_fbox(root, "TransomMullion", Vector3(0.0, transom_y, 0.010), Vector3(0.03, transom_h, 0.03), frame_dark)
	_fbox(root, "TransomDivider", Vector3(0.0, hh - rail - transom_h - 0.02, 0.0),
		Vector3(width - rail * 2.0, 0.04, depth), frame_mat)
	# Section mullions divide wide modules into equal bays.
	for i: int in range(1, sections):
		var mx: float = -width * 0.5 + width * float(i) / float(sections)
		_fbox(root, "Mullion_%d" % i, Vector3(mx, (-transom_h - 0.04) * 0.5, 0.025),
			Vector3(0.03, height - rail * 2.0 - transom_h - 0.04, 0.04), frame_dark)
	# B. Operable jalousie section: one separate, angled blade per louvre.
	var operable_top: float = hh - rail - transom_h - 0.04
	var operable_bottom: float = -hh + rail
	var operable_h: float = operable_top - operable_bottom
	var count: int = 5
	if operable_h > 0.85:
		count = 6
	if operable_h > 1.05:
		count = 7
	var pitch: float = operable_h / float(count)
	for i: int in count:
		var by: float = operable_bottom + pitch * (float(i) + 0.5)
		_fbox(root, "Blade_%d" % i, Vector3(0.0, by, 0.0),
			Vector3(width - rail * 2.0 - 0.01, pitch * 0.92, 0.012), glass_mat,
			Vector3(-0.55, 0.0, 0.0))
	return root


## A complete classroom door: deep-green metal frame, panelled leaf, three hinges,
## lever handle and lockset. It adds no collision, preserving the existing
## walk-through doorway accessibility (the opening itself is the wall gap).
##
## The leaf is folded fully back (180 degrees) alongside the exterior wall, on the
## side AWAY from the room's centred front window: `hinge_right` doors (the right-hand
## door of each pair, whose window sits to its left) hinge on the right jamb and fold
## right onto the blank pier; left doors hinge left and fold left. The pivot sits just
## off the wall face (WALL_T/2 + 0.04 m clearance + half leaf thickness = z 0.1875
## door-local), so the folded leaf lies nearly wall-flush with its decorated face to
## the corridor and never crosses the window, its frame or its projecting sill.
static func _classroom_door(parent: Node3D, door_name: String, floor_point: Vector3,
		yaw: float = 0.0, hinge_right: bool = false) -> Node3D:
	var frame_mat: StandardMaterial3D = _furniture_material(DOOR_GREEN, 0.55, 0.15)
	var leaf_mat: StandardMaterial3D = _furniture_material(DOOR_GREEN.darkened(0.08), 0.58, 0.10)
	var panel_mat: StandardMaterial3D = _furniture_material(DOOR_GREEN.darkened(0.22), 0.62, 0.08)
	var steel: StandardMaterial3D = _furniture_material(Color(0.22, 0.22, 0.24), 0.35, 0.55)
	var root: Node3D = Node3D.new()
	root.name = door_name
	root.position = floor_point
	root.rotation.y = yaw
	parent.add_child(root)
	# A. Frame: two jambs and a header around the 0.90 x 2.10 opening.
	_fbox(root, "FrameLeft", Vector3(-0.425, 1.05, 0.07), Vector3(0.05, 2.10, 0.14), frame_mat)
	_fbox(root, "FrameRight", Vector3(0.425, 1.05, 0.07), Vector3(0.05, 2.10, 0.14), frame_mat)
	_fbox(root, "FrameHeader", Vector3(0.0, 2.075, 0.07), Vector3(0.90, 0.05, 0.14), frame_mat)
	# B. Panelled leaf folded fully back (180 degrees) alongside the wall on the
	# hinge side. `side` is -1 for a left jamb, +1 for a right jamb; every
	# pivot-local x is mirrored by it so the leaf, panels and hardware land on the
	# correct side with the decorated face still looking back to the corridor
	# (the PI pivot rotation turns pivot-local -Z onto door-local +Z either way).
	var side: float = 1.0 if hinge_right else -1.0
	var leaf_t: float = 0.045
	var pivot_z: float = WALL_T * 0.5 + 0.04 + leaf_t * 0.5
	var pivot: Node3D = Node3D.new()
	pivot.name = "HingePivot"
	pivot.position = Vector3(0.42 * side, 0.0, pivot_z)
	pivot.rotation.y = PI
	root.add_child(pivot)
	_fbox(pivot, "Leaf", Vector3(-0.42 * side, 1.03, 0.0), Vector3(0.84, 2.04, leaf_t), leaf_mat)
	_fbox(pivot, "PanelUpper", Vector3(-0.42 * side, 1.52, -0.026), Vector3(0.58, 0.74, 0.012), leaf_mat)
	_fbox(pivot, "PanelUpperInset", Vector3(-0.42 * side, 1.52, -0.032), Vector3(0.50, 0.66, 0.008), panel_mat)
	_fbox(pivot, "PanelLower", Vector3(-0.42 * side, 0.55, -0.026), Vector3(0.58, 0.62, 0.012), leaf_mat)
	_fbox(pivot, "PanelLowerInset", Vector3(-0.42 * side, 0.55, -0.032), Vector3(0.50, 0.54, 0.008), panel_mat)
	# C. Hardware: hinges stay on the jamb, with short straps out to the folded leaf;
	# lever and lockset ride the corridor-facing side of the leaf at its outer edge.
	# Strap span is derived from the pivot offset: door-local from inside the jamb
	# front (z 0.10) to just past the leaf centre plane, converted to pivot-local.
	var strap_len: float = pivot_z + 0.01 - 0.10
	var strap_local_z: float = pivot_z - (0.10 + pivot_z + 0.01) * 0.5
	for i: int in 3:
		var hy: float = 0.45 + float(i) * 0.58
		_fbox(root, "Hinge_%d" % i, Vector3(0.405 * side, hy, 0.120),
			Vector3(0.025, 0.11, 0.018), steel)
		_fbox(pivot, "HingeStrap_%d" % i, Vector3(-0.015 * side, hy, strap_local_z),
			Vector3(0.03, 0.10, strap_len), steel)
	_fbox(pivot, "HandlePlate", Vector3(-0.77 * side, 1.02, -0.028), Vector3(0.05, 0.16, 0.012), steel)
	_fbox(pivot, "HandleLever", Vector3(-0.72 * side, 1.02, -0.045), Vector3(0.11, 0.022, 0.022), steel)
	_fbox(pivot, "Lockset", Vector3(-0.77 * side, 0.90, -0.045), Vector3(0.035, 0.05, 0.018), steel)
	return root


## Matte school concrete: fully rough, dielectric and with the specular lobe
## disabled, so it reads as painted concrete instead of polished stone under
## the village's bright sky ambient.
static func _matte_concrete() -> StandardMaterial3D:
	var key: String = "matte_concrete"
	if _furniture_materials.has(key):
		return _furniture_materials[key] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = CONCRETE
	material.roughness = 0.95
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_furniture_materials[key] = material
	return material


## Materials for the learner furniture. Kept apart from `_materials` (keyed by colour only)
## because beech, moulded plastic and powder-coated steel need different roughness/metallic.
static func _furniture_material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s|%.2f|%.2f" % [color.to_html(false), roughness, metallic]
	if _furniture_materials.has(key):
		return _furniture_materials[key] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_furniture_materials[key] = material
	return material


## A box drawn with a caller-supplied material instead of the building's flat colour cache.
static func _fbox(
	parent: Node3D, name: String, centre: Vector3, size: Vector3,
	material: Material, rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	return _box(parent, name, centre, size, Color.WHITE, null, false, rot, material)


static func _mesh_instance(
	parent: Node3D, name: String, mesh: Mesh, centre: Vector3,
	material: Material, rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = name
	instance.mesh = mesh
	instance.position = centre
	instance.rotation = rot
	instance.material_override = material
	parent.add_child(instance)
	return instance


## One round steel tube: the shared member of every furniture frame.
static func _tube(
	parent: Node3D, name: String, centre: Vector3, radius: float, height: float,
	material: Material, rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 8
	cylinder.rings = 1
	return _mesh_instance(parent, name, cylinder, centre, material, rot)


## Invisible collision box. Furniture colliders join the room's own StaticBody3D, so they
## inherit the building transform (including B's -90 degree yaw) exactly like the walls.
static func _collider(body: StaticBody3D, name: String, centre: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = name
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	shape_node.transform = Transform3D(Basis(Vector3.UP, yaw), centre)
	body.add_child(shape_node)


## A slab with rounded corners: the tabletop, seat and backrest profile. One mesh is
## generated per distinct size and shared by every desk/chair instance.
## One slab vertex with a UV, so the mesh carries the same attribute set as
## the box meshes the batcher merges it with.
static func _slab_vertex(st: SurfaceTool, v: Vector3) -> void:
	st.set_uv(Vector2(v.x + v.z, v.y))
	st.add_vertex(v)


static func _rounded_slab(width: float, depth: float, corner: float, thickness: float) -> ArrayMesh:
	var key: String = "%.3f|%.3f|%.3f|%.3f" % [width, depth, corner, thickness]
	if _slab_meshes.has(key):
		return _slab_meshes[key] as ArrayMesh
	var r: float = minf(corner, minf(width, depth) * 0.45)
	var hw: float = width * 0.5 - r
	var hd: float = depth * 0.5 - r
	var centres: Array[Vector2] = [Vector2(hw, hd), Vector2(-hw, hd), Vector2(-hw, -hd), Vector2(hw, -hd)]
	var outline: Array[Vector2] = []
	for ci: int in centres.size():
		var base: float = float(ci) * PI * 0.5
		for i: int in 4:
			var a: float = base + float(i) * (PI * 0.5 / 3.0)
			outline.append(centres[ci] + Vector2(cos(a), sin(a)) * r)
	var half: float = thickness * 0.5
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = outline.size()
	for i: int in n:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % n]
		st.set_normal(Vector3.UP)
		_slab_vertex(st, Vector3(0.0, half, 0.0))
		_slab_vertex(st, Vector3(b.x, half, b.y))
		_slab_vertex(st, Vector3(a.x, half, a.y))
		st.set_normal(Vector3.DOWN)
		_slab_vertex(st, Vector3(0.0, -half, 0.0))
		_slab_vertex(st, Vector3(a.x, -half, a.y))
		_slab_vertex(st, Vector3(b.x, -half, b.y))
		var outward: Vector3 = Vector3(b.y - a.y, 0.0, -(b.x - a.x)).normalized()
		st.set_normal(outward)
		_slab_vertex(st, Vector3(a.x, -half, a.y))
		_slab_vertex(st, Vector3(b.x, -half, b.y))
		_slab_vertex(st, Vector3(b.x, half, b.y))
		_slab_vertex(st, Vector3(a.x, -half, a.y))
		_slab_vertex(st, Vector3(b.x, half, b.y))
		_slab_vertex(st, Vector3(a.x, half, a.y))
	# UVs, tangents and indices keep the slab mergeable by the static batcher
	# alongside the indexed box pieces sharing its material.
	st.generate_tangents()
	st.index()
	var mesh: ArrayMesh = st.commit()
	_slab_meshes[key] = mesh
	return mesh


## One learner's desk: laminate top, black steel frame, modesty panel and wire shelf.
## `origin` is the floor point at the desk centre; the desk faces local -Z, so the
## learner's chair sits at local +Z.
static func _student_desk(parent: Node3D, body: StaticBody3D, name: String, origin: Vector3) -> void:
	var beech: StandardMaterial3D = _furniture_material(FURNITURE_BEECH, 0.62)
	var beech_edge: StandardMaterial3D = _furniture_material(FURNITURE_BEECH.darkened(0.14), 0.66)
	var steel: StandardMaterial3D = _furniture_material(FURNITURE_STEEL, 0.42, 0.35)
	var root: Node3D = Node3D.new()
	root.name = name
	root.position = origin
	parent.add_child(root)
	# A. Rounded laminate top with a visible edge band.
	_mesh_instance(root, name + "_Top", _rounded_slab(DESK_LENGTH, DESK_WIDTH, 0.045, 0.032),
		Vector3(0.0, DESK_TOP_H - 0.016, 0.0), beech)
	_fbox(root, name + "_EdgeBand", Vector3(0.0, DESK_TOP_H - 0.045, 0.0),
		Vector3(DESK_LENGTH - 0.05, 0.018, DESK_WIDTH - 0.05), beech_edge)
	# B. Black tubular steel frame: legs, perimeter rails, lower braces and diagonals.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_tube(root, "%s_Leg_%d_%d" % [name, int(sx), int(sz)],
				Vector3(sx * 0.265, 0.31, sz * 0.165), 0.014, 0.62, steel)
	_fbox(root, name + "_RailFront", Vector3(0.0, 0.595, -0.165), Vector3(0.54, 0.035, 0.03), steel)
	_fbox(root, name + "_RailBack", Vector3(0.0, 0.595, 0.165), Vector3(0.54, 0.035, 0.03), steel)
	_fbox(root, name + "_RailLeft", Vector3(-0.265, 0.595, 0.0), Vector3(0.03, 0.035, 0.34), steel)
	_fbox(root, name + "_RailRight", Vector3(0.265, 0.595, 0.0), Vector3(0.03, 0.035, 0.34), steel)
	_fbox(root, name + "_BraceLeft", Vector3(-0.265, 0.13, 0.0), Vector3(0.024, 0.024, 0.32), steel)
	_fbox(root, name + "_BraceRight", Vector3(0.265, 0.13, 0.0), Vector3(0.024, 0.024, 0.32), steel)
	_fbox(root, name + "_BraceRear", Vector3(0.0, 0.13, 0.165), Vector3(0.52, 0.024, 0.024), steel)
	_fbox(root, name + "_DiagLeft", Vector3(-0.265, 0.36, 0.0), Vector3(0.02, 0.02, 0.42), steel, Vector3(0.75, 0.0, 0.0))
	_fbox(root, name + "_DiagRight", Vector3(0.265, 0.36, 0.0), Vector3(0.02, 0.02, 0.42), steel, Vector3(0.75, 0.0, 0.0))
	# C. Modesty panel on the classroom side.
	_fbox(root, name + "_Modesty", Vector3(0.0, 0.46, -0.172), Vector3(0.50, 0.26, 0.018), beech_edge)
	# D. Wire-mesh storage shelf, below knee height.
	_fbox(root, name + "_ShelfFrame", Vector3(0.0, 0.14, 0.0), Vector3(0.46, 0.018, 0.28), steel)
	for i: int in 3:
		_fbox(root, "%s_ShelfWire_%d" % [name, i],
			Vector3(-0.13 + float(i) * 0.13, 0.166, 0.0), Vector3(0.014, 0.014, 0.26), steel)
	# One compact collider for the whole desk envelope (legs included).
	_collider(body, name + "_Collision", origin + Vector3(0.0, DESK_TOP_H * 0.5, 0.0),
		Vector3(DESK_LENGTH - 0.02, DESK_TOP_H, DESK_WIDTH - 0.02))


## One learner's chair: moulded seat and backrest on a black steel frame. `yaw` turns the
## whole chair; yaw 0 faces local -Z (toward the board).
static func _student_chair(parent: Node3D, body: StaticBody3D, name: String, origin: Vector3, yaw: float = 0.0) -> void:
	var plastic: StandardMaterial3D = _furniture_material(FURNITURE_TAN, 0.50)
	var plastic_edge: StandardMaterial3D = _furniture_material(FURNITURE_TAN.darkened(0.12), 0.52)
	var steel: StandardMaterial3D = _furniture_material(FURNITURE_STEEL, 0.42, 0.35)
	var root: Node3D = Node3D.new()
	root.name = name
	root.position = origin
	root.rotation.y = yaw
	parent.add_child(root)
	# A. Moulded HDPE seat.
	_mesh_instance(root, name + "_Seat", _rounded_slab(CHAIR_SEAT_W, CHAIR_SEAT_D, 0.05, 0.038),
		Vector3(0.0, CHAIR_SEAT_H - 0.019, 0.0), plastic)
	_fbox(root, name + "_SeatLip", Vector3(0.0, CHAIR_SEAT_H - 0.045, 0.145),
		Vector3(CHAIR_SEAT_W - 0.05, 0.018, 0.07), plastic_edge)
	# B. Separate, slightly reclined backrest.
	var back: Node3D = Node3D.new()
	back.name = name + "_Back"
	back.position = Vector3(0.0, 0.54, 0.155)
	back.rotation.x = -0.10
	root.add_child(back)
	_mesh_instance(back, name + "_Backrest", _rounded_slab(CHAIR_BACK_W, 0.28, 0.04, 0.03),
		Vector3.ZERO, plastic, Vector3(-PI * 0.5, 0.0, 0.0))
	_fbox(back, name + "_BackLip", Vector3(0.0, -0.125, -0.012),
		Vector3(CHAIR_BACK_W - 0.05, 0.03, 0.022), plastic_edge)
	# C. Steel frame: legs, back supports, seat rails, braces and floor glides.
	for sx: float in [-1.0, 1.0]:
		_tube(root, "%s_BackSupport_%d" % [name, int(sx)],
			Vector3(sx * 0.165, 0.47, 0.155), 0.012, 0.26, steel, Vector3(-0.10, 0.0, 0.0))
		for sz: float in [-1.0, 1.0]:
			_tube(root, "%s_Leg_%d_%d" % [name, int(sx), int(sz)],
				Vector3(sx * 0.155, CHAIR_SEAT_H * 0.5, sz * 0.155), 0.013, CHAIR_SEAT_H, steel)
			_tube(root, "%s_Glide_%d_%d" % [name, int(sx), int(sz)],
				Vector3(sx * 0.155, 0.012, sz * 0.155), 0.018, 0.024, plastic_edge)
	_fbox(root, name + "_SeatRailLeft", Vector3(-0.155, 0.355, 0.0), Vector3(0.024, 0.024, 0.30), steel)
	_fbox(root, name + "_SeatRailRight", Vector3(0.155, 0.355, 0.0), Vector3(0.024, 0.024, 0.30), steel)
	_fbox(root, name + "_BraceFront", Vector3(0.0, 0.115, -0.155), Vector3(0.30, 0.022, 0.022), steel)
	_fbox(root, name + "_BraceRear", Vector3(0.0, 0.115, 0.155), Vector3(0.30, 0.022, 0.022), steel)
	var basis: Basis = Basis(Vector3.UP, yaw)
	_collider(body, name + "_SeatCollision", origin + basis * Vector3(0.0, 0.20, 0.0),
		Vector3(CHAIR_SEAT_W, 0.40, CHAIR_SEAT_D), yaw)
	_collider(body, name + "_BackCollision", origin + basis * Vector3(0.0, 0.545, 0.165),
		Vector3(CHAIR_BACK_W, 0.31, 0.06), yaw)


## The teacher's station: 1.20 x 0.60 m wooden desk on a steel frame, with front/side
## panels and one pull-out drawer on the teacher's side (-Z).
static func _teacher_desk(parent: Node3D, body: StaticBody3D, name: String, origin: Vector3) -> void:
	var beech: StandardMaterial3D = _furniture_material(FURNITURE_BEECH, 0.62)
	var beech_edge: StandardMaterial3D = _furniture_material(FURNITURE_BEECH.darkened(0.14), 0.66)
	var steel: StandardMaterial3D = _furniture_material(FURNITURE_STEEL, 0.42, 0.35)
	var root: Node3D = Node3D.new()
	root.name = name
	root.position = origin
	parent.add_child(root)
	_mesh_instance(root, name + "_Top", _rounded_slab(TEACHER_DESK_L, TEACHER_DESK_W, 0.05, 0.04),
		Vector3(0.0, TEACHER_DESK_H - 0.02, 0.0), beech)
	_fbox(root, name + "_EdgeBand", Vector3(0.0, TEACHER_DESK_H - 0.055, 0.0),
		Vector3(TEACHER_DESK_L - 0.06, 0.02, TEACHER_DESK_W - 0.06), beech_edge)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_tube(root, "%s_Leg_%d_%d" % [name, int(sx), int(sz)],
				Vector3(sx * 0.55, 0.355, sz * 0.26), 0.017, 0.71, steel)
	_fbox(root, name + "_RailFront", Vector3(0.0, 0.66, 0.26), Vector3(1.06, 0.04, 0.03), steel)
	_fbox(root, name + "_RailBack", Vector3(0.0, 0.66, -0.26), Vector3(1.06, 0.04, 0.03), steel)
	_fbox(root, name + "_RailLeft", Vector3(-0.55, 0.66, 0.0), Vector3(0.03, 0.04, 0.49), steel)
	_fbox(root, name + "_RailRight", Vector3(0.55, 0.66, 0.0), Vector3(0.03, 0.04, 0.49), steel)
	# Front and side panels keep the station readable from the classroom.
	_fbox(root, name + "_FrontPanel", Vector3(0.0, 0.42, 0.275),
		Vector3(TEACHER_DESK_L - 0.12, 0.50, 0.022), beech_edge)
	_fbox(root, name + "_SidePanelLeft", Vector3(-0.575, 0.42, 0.0),
		Vector3(0.022, 0.50, TEACHER_DESK_W - 0.12), beech_edge)
	_fbox(root, name + "_SidePanelRight", Vector3(0.575, 0.42, 0.0),
		Vector3(0.022, 0.50, TEACHER_DESK_W - 0.12), beech_edge)
	# One pull-out drawer facing the teacher.
	_fbox(root, name + "_DrawerFace", Vector3(0.0, 0.58, -0.285), Vector3(0.52, 0.16, 0.025), beech)
	_fbox(root, name + "_DrawerHandle", Vector3(0.0, 0.58, -0.305), Vector3(0.16, 0.022, 0.02), steel)
	_fbox(root, name + "_DrawerBox", Vector3(0.0, 0.58, -0.10), Vector3(0.48, 0.13, 0.34), beech_edge)
	_collider(body, name + "_Collision", origin + Vector3(0.0, TEACHER_DESK_H * 0.5, 0.0),
		Vector3(TEACHER_DESK_L - 0.02, TEACHER_DESK_H, TEACHER_DESK_W - 0.02))


## Traditional framed classroom chalkboard: matte forest-green writing surface, dark
## hardwood frame, full-width chalk ledge with chalk and an eraser. It is mounted flat
## on the teaching wall, which keeps its own collision, so the board adds none.
## The root is the only node named "_Board" (verify_school counts one per room).
static func _blackboard(parent: Node3D, prefix: String, cx: float, room_w: float, floor_y: float) -> void:
	var surface_mat: StandardMaterial3D = _furniture_material(Color("285b43"), 0.95)
	var residue_mat: StandardMaterial3D = _furniture_material(Color(0.31, 0.45, 0.38), 0.95)
	var frame_mat: StandardMaterial3D = _furniture_material(Color("4a2f1e"), 0.72)
	var grain_mat: StandardMaterial3D = _furniture_material(Color("33200f"), 0.78)
	var chalk_mat: StandardMaterial3D = _furniture_material(Color(0.96, 0.96, 0.92), 0.90)
	var felt_mat: StandardMaterial3D = _furniture_material(Color(0.14, 0.14, 0.14), 0.95)
	var root: Node3D = Node3D.new()
	root.name = "%s_Board" % prefix
	# Flush with the teaching wall's inner face (wall centre -6.0, thickness 0.25).
	root.position = Vector3(cx, floor_y, -5.875)
	parent.add_child(root)
	# DepEd reference 4.88 x 1.22 m, narrowed only if a smaller room needs the margin.
	var board_w: float = minf(4.88, room_w - 0.90)
	var board_h: float = 1.22
	# Centre 1.61 m above the floor: bottom edge at 1.00 m (reachable by a Grade 3
	# learner), top at 2.22 m (teacher reach), centred on seated eye level.
	var board_mid: float = 1.61
	var frame: float = 0.07
	var depth: float = 0.05
	# Writing surface: dark backing, then the matte green face with visible thickness.
	_fbox(root, "Backing", Vector3(0.0, board_mid, 0.012),
		Vector3(board_w + 0.04, board_h + 0.04, 0.024), frame_mat)
	_fbox(root, "Surface", Vector3(0.0, board_mid, 0.036),
		Vector3(board_w, board_h, 0.028), surface_mat)
	# Faint erased-chalk residue, kept subtle.
	_fbox(root, "ResidueA", Vector3(-0.90, board_mid + 0.25, 0.051),
		Vector3(0.90, 0.035, 0.004), residue_mat)
	_fbox(root, "ResidueB", Vector3(0.80, board_mid - 0.30, 0.051),
		Vector3(1.30, 0.028, 0.004), residue_mat)
	# Hardwood frame: long rails full width, side rails between them.
	var outer_w: float = board_w + frame * 2.0
	_fbox(root, "FrameTop", Vector3(0.0, board_mid + board_h * 0.5 + frame * 0.5, 0.03),
		Vector3(outer_w, frame, depth), frame_mat)
	_fbox(root, "FrameBottom", Vector3(0.0, board_mid - board_h * 0.5 - frame * 0.5, 0.03),
		Vector3(outer_w, frame, depth), frame_mat)
	_fbox(root, "FrameLeft", Vector3(-board_w * 0.5 - frame * 0.5, board_mid, 0.03),
		Vector3(frame, board_h, depth), frame_mat)
	_fbox(root, "FrameRight", Vector3(board_w * 0.5 + frame * 0.5, board_mid, 0.03),
		Vector3(frame, board_h, depth), frame_mat)
	# Corner blocks read as joined mitres.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			_fbox(root, "Corner_%d_%d" % [int(sx), int(sy)],
				Vector3(sx * (board_w * 0.5 + frame * 0.5), board_mid + sy * (board_h * 0.5 + frame * 0.5), 0.035),
				Vector3(frame * 1.02, frame * 1.02, depth + 0.006), grain_mat)
	# Subtle grain lines on the rails.
	_fbox(root, "GrainTop", Vector3(0.0, board_mid + board_h * 0.5 + frame * 0.62, depth - 0.004),
		Vector3(outer_w - 0.18, 0.008, 0.004), grain_mat)
	_fbox(root, "GrainBottom", Vector3(0.0, board_mid - board_h * 0.5 - frame * 0.38, depth - 0.004),
		Vector3(outer_w - 0.18, 0.006, 0.004), grain_mat)
	# Continuous chalk ledge on three brackets.
	var ledge_y: float = board_mid - board_h * 0.5 - frame - 0.035
	var ledge_w: float = board_w - 0.06
	_fbox(root, "Ledge", Vector3(0.0, ledge_y, 0.085), Vector3(ledge_w, 0.03, 0.13), frame_mat)
	_fbox(root, "LedgeLip", Vector3(0.0, ledge_y + 0.018, 0.145), Vector3(ledge_w, 0.022, 0.012), grain_mat)
	for i: int in 3:
		var bx: float = -ledge_w * 0.5 + 0.10 + float(i) * (ledge_w - 0.20) * 0.5
		_fbox(root, "Bracket_%d" % i, Vector3(bx, ledge_y - 0.055, 0.045),
			Vector3(0.025, 0.08, 0.07), grain_mat, Vector3(-0.6, 0.0, 0.0))
	# Accessories sit on the ledge top (no floating, no penetration).
	var ledge_top: float = ledge_y + 0.015
	var chalk_y: float = ledge_top + 0.006
	_fbox(root, "Chalk_0", Vector3(-1.35, chalk_y, 0.090), Vector3(0.07, 0.012, 0.012), chalk_mat, Vector3(0.0, 0.20, 0.0))
	_fbox(root, "Chalk_1", Vector3(-1.22, chalk_y, 0.100), Vector3(0.06, 0.012, 0.012), chalk_mat, Vector3(0.0, -0.15, 0.0))
	_fbox(root, "Chalk_2", Vector3(0.85, chalk_y, 0.095), Vector3(0.05, 0.012, 0.012), chalk_mat, Vector3(0.0, 0.40, 0.0))
	# Eraser: felt pad on the ledge, wooden body above it.
	_fbox(root, "EraserFelt", Vector3(1.35, chalk_y, 0.095), Vector3(0.125, 0.012, 0.046), felt_mat)
	_fbox(root, "EraserBody", Vector3(1.35, chalk_y + 0.020, 0.095), Vector3(0.13, 0.028, 0.05), frame_mat)


## Elementary science-lab stool: round seat on a steel post with a foot ring.
static func _lab_stool(parent: Node3D, body: StaticBody3D, name: String, origin: Vector3) -> void:
	var steel: StandardMaterial3D = _furniture_material(FURNITURE_STEEL, 0.42, 0.35)
	var seat_mat: StandardMaterial3D = _furniture_material(FURNITURE_TAN, 0.50)
	var root: Node3D = Node3D.new()
	root.name = name
	root.position = origin
	parent.add_child(root)
	_tube(root, name + "_Seat", Vector3(0.0, 0.45, 0.0), 0.17, 0.05, seat_mat)
	_tube(root, name + "_Post", Vector3(0.0, 0.225, 0.0), 0.03, 0.43, steel)
	_tube(root, name + "_FootRing", Vector3(0.0, 0.14, 0.0), 0.13, 0.02, steel)
	_tube(root, name + "_Base", Vector3(0.0, 0.02, 0.0), 0.15, 0.04, steel)
	_collider(body, name + "_Collision", origin + Vector3(0.0, 0.225, 0.0), Vector3(0.32, 0.45, 0.32))


## Themed bulletin board replacing the chalkboard in C's special rooms.
static func _display_board(parent: Node3D, prefix: String, cx: float, floor_y: float, theme: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "%s_DisplayBoard" % prefix
	root.position = Vector3(cx, floor_y, -5.86)
	parent.add_child(root)
	var frame_mat: StandardMaterial3D = _furniture_material(FURNITURE_BEECH.darkened(0.18), 0.70)
	var cork_mat: StandardMaterial3D = _furniture_material(Color(0.72, 0.56, 0.36), 0.92)
	var paper_mat: StandardMaterial3D = _furniture_material(Color(0.96, 0.95, 0.88), 0.85)
	var colour_a: StandardMaterial3D = _furniture_material(Color(0.30, 0.55, 0.78), 0.70)
	var colour_b: StandardMaterial3D = _furniture_material(Color(0.83, 0.36, 0.33), 0.70)
	var colour_c: StandardMaterial3D = _furniture_material(Color(0.95, 0.72, 0.24), 0.65)
	var green: StandardMaterial3D = _furniture_material(Color(0.30, 0.55, 0.35), 0.70)
	var white: StandardMaterial3D = _furniture_material(Color(0.97, 0.97, 0.94), 0.80)
	var w: float = 3.40
	var h: float = 1.10
	var y: float = 1.55
	_fbox(root, "FrameTop", Vector3(0.0, y + h * 0.5 + 0.04, 0.02), Vector3(w + 0.16, 0.08, 0.06), frame_mat)
	_fbox(root, "FrameBottom", Vector3(0.0, y - h * 0.5 - 0.04, 0.02), Vector3(w + 0.16, 0.08, 0.06), frame_mat)
	_fbox(root, "FrameLeft", Vector3(-w * 0.5 - 0.04, y, 0.02), Vector3(0.08, h, 0.06), frame_mat)
	_fbox(root, "FrameRight", Vector3(w * 0.5 + 0.04, y, 0.02), Vector3(0.08, h, 0.06), frame_mat)
	_fbox(root, "Cork", Vector3(0.0, y, 0.0), Vector3(w, h, 0.03), cork_mat)
	_fbox(root, "Header", Vector3(0.0, y + h * 0.5 + 0.18, 0.02), Vector3(w * 0.7, 0.20, 0.05), frame_mat)
	var heading: Label3D = Label3D.new()
	var headings: Dictionary = {
		"library": "OUR LIBRARY", "reading": "READING NOOK", "science": "SCIENCE CORNER",
		"office": "SCHOOL INFORMATION", "faculty": "FACULTY ANNOUNCEMENTS",
		"clinic": "HEALTH & SAFETY", "guidance": "GUIDANCE CORNER", "canteen": "HEALTHY MENU",
	}
	heading.text = str(headings.get(theme, "INFORMATION"))
	heading.font_size = 64
	heading.pixel_size = 0.0045
	heading.modulate = Color(0.98, 0.96, 0.85)
	heading.outline_size = 8
	heading.outline_modulate = Color(0.18, 0.12, 0.06)
	heading.position = Vector3(0.0, y + h * 0.5 + 0.18, 0.06)
	root.add_child(heading)
	if theme == "science":
		_tube(root, "Sun", Vector3(-1.10, y + 0.22, 0.05), 0.12, 0.02, colour_c, Vector3(PI * 0.5, 0.0, 0.0))
		for i: int in 3:
			_tube(root, "Planet_%d" % i, Vector3(-0.80 + float(i) * 0.18, y + 0.22 + float(i - 1) * 0.10, 0.05),
				0.045 + 0.015 * float(i), 0.02, colour_a if i != 1 else colour_b, Vector3(PI * 0.5, 0.0, 0.0))
		_fbox(root, "PlantStem", Vector3(0.35, y + 0.02, 0.05), Vector3(0.03, 0.50, 0.02), green)
		for i: int in 2:
			_fbox(root, "Leaf_%d" % i, Vector3(0.35 + (0.08 if i == 0 else -0.08), y + 0.10 + float(i) * 0.14, 0.05),
				Vector3(0.18, 0.07, 0.02), green, Vector3(0.0, 0.0, 0.5 if i == 0 else -0.5))
		_fbox(root, "CrossV", Vector3(1.10, y + 0.05, 0.05), Vector3(0.06, 0.28, 0.02), colour_b)
		_fbox(root, "CrossH", Vector3(1.10, y + 0.09, 0.05), Vector3(0.22, 0.06, 0.02), colour_b)
		_fbox(root, "SafetyCard", Vector3(1.10, y - 0.22, 0.04), Vector3(0.34, 0.20, 0.02), paper_mat)
	elif theme == "office":
		# Mission/vision cards, a school shield and a small flag, no invented data.
		for i: int in 2:
			_fbox(root, "InfoCard_%d" % i, Vector3(-0.95 + float(i) * 0.70, y + 0.12, 0.04),
				Vector3(0.58, 0.42, 0.02), paper_mat)
		_fbox(root, "Shield", Vector3(0.25, y + 0.08, 0.05), Vector3(0.34, 0.42, 0.02), colour_a)
		_fbox(root, "ShieldStar", Vector3(0.25, y + 0.12, 0.07), Vector3(0.14, 0.14, 0.02), colour_c, Vector3(0.0, 0.0, PI * 0.25))
		_fbox(root, "MiniFlagBlue", Vector3(0.95, y + 0.18, 0.05), Vector3(0.44, 0.15, 0.02), colour_a)
		_fbox(root, "MiniFlagRed", Vector3(0.95, y + 0.03, 0.05), Vector3(0.44, 0.15, 0.02), colour_b)
		_fbox(root, "MiniFlagHoist", Vector3(0.77, y + 0.105, 0.06), Vector3(0.10, 0.30, 0.02), white)
	elif theme == "faculty":
		# Calendar grid, a wall clock and pinned reminders.
		for i: int in 6:
			_fbox(root, "Calendar_%d" % i, Vector3(-1.15 + float(i % 3) * 0.22, y + 0.16 - float(i / 3) * 0.20, 0.04),
				Vector3(0.18, 0.16, 0.02), paper_mat)
		_tube(root, "ClockFace", Vector3(-0.35, y + 0.05, 0.05), 0.14, 0.02, white, Vector3(PI * 0.5, 0.0, 0.0))
		_fbox(root, "ClockHandH", Vector3(-0.35, y + 0.05, 0.07), Vector3(0.09, 0.02, 0.01), colour_b)
		_fbox(root, "ClockHandV", Vector3(-0.35, y + 0.10, 0.07), Vector3(0.02, 0.09, 0.01), colour_b)
		for i: int in 2:
			_fbox(root, "Note_%d" % i, Vector3(0.55 + float(i) * 0.40, y + 0.10 - float(i) * 0.16, 0.04),
				Vector3(0.30, 0.22, 0.02), colour_c if i == 0 else colour_a)
	elif theme == "clinic":
		# First-aid cross, handwashing droplets, soap and a healthy-habits card.
		_fbox(root, "AidBox", Vector3(-1.10, y + 0.05, 0.04), Vector3(0.36, 0.30, 0.03), white)
		_fbox(root, "AidCrossV", Vector3(-1.10, y + 0.05, 0.06), Vector3(0.07, 0.24, 0.01), colour_b)
		_fbox(root, "AidCrossH", Vector3(-1.10, y + 0.05, 0.06), Vector3(0.22, 0.07, 0.01), colour_b)
		for i: int in 3:
			_tube(root, "Drop_%d" % i, Vector3(-0.30 + float(i) * 0.22, y + 0.18 - float(i % 2) * 0.08, 0.05),
				0.05, 0.02, colour_a, Vector3(PI * 0.5, 0.0, 0.0))
		_fbox(root, "Soap", Vector3(0.35, y - 0.05, 0.05), Vector3(0.26, 0.12, 0.03), colour_c)
		_fbox(root, "HabitCard", Vector3(1.05, y + 0.02, 0.04), Vector3(0.34, 0.44, 0.02), paper_mat)
	elif theme == "guidance":
		# A heart, a friendly face and two encouragement cards.
		_tube(root, "HeartL", Vector3(-1.05, y + 0.14, 0.05), 0.10, 0.02, colour_b, Vector3(PI * 0.5, 0.0, 0.0))
		_tube(root, "HeartR", Vector3(-0.87, y + 0.14, 0.05), 0.10, 0.02, colour_b, Vector3(PI * 0.5, 0.0, 0.0))
		_fbox(root, "HeartTip", Vector3(-0.96, y - 0.02, 0.05), Vector3(0.22, 0.22, 0.02), colour_b, Vector3(0.0, 0.0, PI * 0.25))
		_tube(root, "Face", Vector3(-0.10, y + 0.08, 0.05), 0.16, 0.02, colour_c, Vector3(PI * 0.5, 0.0, 0.0))
		for i: int in 2:
			_fbox(root, "Card_%d" % i, Vector3(0.70 + float(i) * 0.50, y + 0.10, 0.04),
				Vector3(0.36, 0.42, 0.02), colour_a if i == 0 else green)
	elif theme == "canteen":
		# Healthy food: apple, carrot, water, plate and green/yellow category tags.
		_tube(root, "Apple", Vector3(-1.15, y + 0.06, 0.05), 0.12, 0.03, colour_b, Vector3(PI * 0.5, 0.0, 0.0))
		_fbox(root, "AppleLeaf", Vector3(-1.15, y + 0.20, 0.05), Vector3(0.10, 0.05, 0.02), green)
		_fbox(root, "Carrot", Vector3(-0.60, y + 0.02, 0.05), Vector3(0.10, 0.34, 0.02), colour_c, Vector3(0.0, 0.0, 0.35))
		_fbox(root, "CarrotTop", Vector3(-0.66, y + 0.20, 0.05), Vector3(0.12, 0.08, 0.02), green)
		_tube(root, "Water", Vector3(0.15, y + 0.05, 0.05), 0.09, 0.02, colour_a, Vector3(PI * 0.5, 0.0, 0.0))
		_tube(root, "Plate", Vector3(0.85, y + 0.02, 0.05), 0.18, 0.02, white, Vector3(PI * 0.5, 0.0, 0.0))
		_fbox(root, "TagGreen", Vector3(0.85, y + 0.08, 0.07), Vector3(0.14, 0.10, 0.02), green)
		_fbox(root, "TagYellow", Vector3(1.12, y + 0.08, 0.07), Vector3(0.14, 0.10, 0.02), colour_c)
	else:
		for i: int in 4:
			_fbox(root, "Book_%d" % i, Vector3(-1.15 + float(i) * 0.11, y - 0.12, 0.04),
				Vector3(0.07, 0.30, 0.02), [colour_a, colour_b, colour_c, green][i])
		_fbox(root, "OpenBookLeft", Vector3(0.35, y + 0.02, 0.05), Vector3(0.30, 0.22, 0.02), white, Vector3(0.0, 0.0, 0.18))
		_fbox(root, "OpenBookRight", Vector3(0.63, y + 0.02, 0.05), Vector3(0.30, 0.22, 0.02), white, Vector3(0.0, 0.0, -0.18))
		for i: int in 2:
			_fbox(root, "Poster_%d" % i, Vector3(1.05 - float(i) * 0.34, y + 0.18 - float(i) * 0.10, 0.04),
				Vector3(0.26, 0.34, 0.02), colour_c if i == 0 else colour_a)


static func _furniture(parent: Node3D, body: StaticBody3D, prefix: String, cx: float, cy: float, room_w: float, theme: String) -> void:
	var floor_y: float = cy + 0.12
	if theme == "class" or theme == "computer":
		_blackboard(parent, prefix, cx, room_w, floor_y)
	else:
		_display_board(parent, prefix, cx, floor_y, theme)
	# Teacher's workstation in the teaching area, clear of the learner rows.
	if theme != "canteen":
		# The clinic desk is moved west so the examination bed has a real access aisle.
		var teacher_x: float = cx - 1.20 if theme == "clinic" else cx
		var teacher_z: float = -3.90 if theme == "clinic" else -4.85
		_teacher_desk(parent, body, "%s_TeacherDesk" % prefix, Vector3(teacher_x, floor_y, teacher_z))
		_student_chair(parent, body, "%s_TeacherChair" % prefix,
			Vector3(teacher_x, floor_y, teacher_z - 0.55), PI)
	if theme == "class":
		# Three rows facing the board, three columns where the 7 m room allows it.
		# The 1.8 m column pitch and 1.7 m row pitch leave 1.2 m aisles between
		# desks and 0.83 m between a chair back and the next desk for the player.
		var cols: int = 3 if room_w >= 6.5 else 2
		for row: int in 3:
			for col: int in cols:
				var dx: float = (float(col) - float(cols - 1) * 0.5) * 1.80
				var dz: float = -3.20 + float(row) * 1.70
				_student_desk(parent, body, "%s_Desk_%d_%d" % [prefix, row, col],
					Vector3(cx + dx, floor_y, dz))
				_student_chair(parent, body, "%s_Chair_%d_%d" % [prefix, row, col],
					Vector3(cx + dx, floor_y, dz + 0.48))
	if theme == "library" or theme == "reading":
		for i: int in 3:
			_box(parent, "%s_Shelf_%d" % [prefix, i],
				Vector3(cx - room_w * 0.40, cy + 1.10, -3.6 + float(i) * 2.2),
				Vector3(0.35, 2.20, 1.20), WOOD)
		_box(parent, "%s_ReadingTable" % prefix, Vector3(cx + room_w * 0.12, cy + 0.72, -1.0),
			Vector3(room_w * 0.45, 0.08, 1.10), WOOD)
		# Four reading chairs, two per long side, facing the table.
		for i: int in 4:
			var ox: float = cx + room_w * 0.12 + (float(i % 2) - 0.5) * 1.60
			var oz: float = -1.75 if i < 2 else -0.25
			_student_chair(parent, body, "%s_ReadingChair_%d" % [prefix, i],
				Vector3(ox, floor_y, oz), PI if i < 2 else 0.0)
	elif theme == "computer":
		for i: int in 4:
			var dx: float = (float(i) - 1.5) * (room_w * 0.22)
			_box(parent, "%s_ComputerDesk_%d" % [prefix, i], Vector3(cx + dx, cy + 0.74, -2.4),
				Vector3(room_w * 0.19, 0.08, 0.62), CREAM_DARK)
			_box(parent, "%s_Monitor_%d" % [prefix, i], Vector3(cx + dx, cy + 1.06, -2.55),
				Vector3(0.52, 0.42, 0.08), BOARD)
			_student_chair(parent, body, "%s_ComputerChair_%d" % [prefix, i],
				Vector3(cx + dx, floor_y, -1.85))
	elif theme == "science":
		for i: int in 3:
			_box(parent, "%s_Bench_%d" % [prefix, i],
				Vector3(cx + (float(i) - 1.0) * room_w * 0.28, cy + 0.78, -2.4),
				Vector3(room_w * 0.25, 0.10, 0.75), CONCRETE)
			_lab_stool(parent, body, "%s_Stool_%d" % [prefix, i],
				Vector3(cx + (float(i) - 1.0) * room_w * 0.28, floor_y, -1.72))
	elif theme == "office":
		_box(parent, "%s_Cabinet" % prefix, Vector3(cx + room_w * 0.34, cy + 0.75, -5.0),
			Vector3(0.50, 1.50, 0.80), CREAM_DARK)
		# Two visitors face the principal across the desk.
		for i: int in 2:
			_student_chair(parent, body, "%s_VisitorChair_%d" % [prefix, i],
				Vector3(cx - 0.85 + float(i) * 1.70, floor_y, -3.55), 0.0)
	elif theme == "faculty":
		_box(parent, "%s_Cabinet" % prefix, Vector3(cx + room_w * 0.34, cy + 0.75, -5.0),
			Vector3(0.50, 1.50, 0.80), CREAM_DARK)
		# Shared teachers' worktable with chairs on both sides.
		_box(parent, "%s_WorkTable" % prefix, Vector3(cx, cy + 0.74, -2.50),
			Vector3(2.00, 0.08, 0.90), WOOD)
		for i: int in 3:
			_student_chair(parent, body, "%s_StaffChair_%d" % [prefix, i],
				Vector3(cx - 0.60 + float(i) * 0.60, floor_y, -3.20 if i == 1 else -1.80),
				PI if i == 1 else 0.0)
		_student_chair(parent, body, "%s_VisitorChair" % prefix,
			Vector3(cx - room_w * 0.25, floor_y, -4.20), 0.0)
	elif theme == "guidance":
		_box(parent, "%s_Cabinet" % prefix, Vector3(cx + room_w * 0.34, cy + 0.75, -5.0),
			Vector3(0.50, 1.50, 0.80), CREAM_DARK)
		# Two counseling chairs face the counselor; the records cabinet stays closed.
		for i: int in 2:
			_student_chair(parent, body, "%s_CounselingChair_%d" % [prefix, i],
				Vector3(cx - 0.75 + float(i) * 1.50, floor_y, -3.55), 0.0)
	elif theme == "clinic":
		_box(parent, "%s_ExamBed" % prefix, Vector3(cx + 1.80, cy + 0.48, -4.20),
			Vector3(0.85, 0.12, 1.90), WHITE)
		_box(parent, "%s_MedicalCabinet" % prefix, Vector3(cx - 1.76, cy + 0.80, -5.40),
			Vector3(0.45, 1.50, 0.80), CREAM_DARK)
		_sign(parent, "FIRST AID", Vector3(cx - 1.76, cy + 2.10, -5.55), 1.40, 0.36)
		# Waiting area by the entrance, clear of the bed and doorway.
		for i: int in 2:
			_student_chair(parent, body, "%s_WaitingChair_%d" % [prefix, i],
				Vector3(cx - 1.20 + float(i) * 0.90, floor_y, -1.10), 0.0)
		# Privacy screen beside the bed, open at the foot end for access.
		_box(parent, "%s_PrivacyScreen" % prefix, Vector3(cx + 1.22, cy + 0.80, -4.35),
			Vector3(0.03, 1.60, 1.60), CREAM, body, true)
		_box(parent, "%s_FirstAidKit" % prefix, Vector3(cx - 2.55, cy + 1.70, -5.70),
			Vector3(0.30, 0.34, 0.12), WHITE)
	elif theme == "canteen":
		_box(parent, "%s_Counter" % prefix, Vector3(cx, cy + 0.72, -4.8),
			Vector3(room_w * 0.65, 0.14, 0.60), CREAM_DARK)
		# Covered food display and drinking water on the counter.
		for i: int in 2:
			_box(parent, "%s_FoodContainer_%d" % [prefix, i],
				Vector3(cx - 0.80 + float(i) * 1.60, cy + 0.86, -4.80), Vector3(0.55, 0.14, 0.40), GLASS)
		_box(parent, "%s_WaterJug" % prefix, Vector3(cx, cy + 0.90, -4.80), Vector3(0.28, 0.22, 0.28), GLASS)
		# Two tables, two dining chairs each.
		for i: int in 2:
			var tx: float = cx + (float(i) - 0.5) * room_w * 0.45
			_box(parent, "%s_Table_%d" % [prefix, i], Vector3(tx, cy + 0.68, -1.80),
				Vector3(room_w * 0.32, 0.08, 0.70), WOOD)
			_student_chair(parent, body, "%s_CanteenChair_%d_0" % [prefix, i],
				Vector3(tx, floor_y, -1.15), 0.0)
			_student_chair(parent, body, "%s_CanteenChair_%d_1" % [prefix, i],
				Vector3(tx, floor_y, -2.45), PI)


static func _room(
	parent: Node3D, body: StaticBody3D, prefix: String, cx: float, cy: float,
	room_w: float, theme: String
) -> void:
	# Floor top aligns with the corridor finished floor (cy + 0.12) on both storeys.
	# On the upper storey the room floor stops at the corridor's rear edge (z=1.2)
	# so the two finished floors butt-joint instead of overlapping coplanar faces;
	# the corridor box below supplies the floor under the front wall.
	var floor_front_z: float = 2.00 if cy < 0.10 else 1.20
	var floor_depth: float = floor_front_z + 6.00
	var floor_centre_z: float = (floor_front_z - 6.00) * 0.5
	# Ground-floor slabs are the only walking surface inside the building, so they
	# carry collision matching the visual box exactly. Upper-storey room floors sit
	# on the structural slab below and already have collision there.
	var floor_needs_collision: bool = cy < 0.10
	_box(parent, "%s_Floor" % prefix, Vector3(cx, cy + 0.06, floor_centre_z),
		Vector3(room_w - 0.10, 0.12, floor_depth), CONCRETE,
		body if floor_needs_collision else null, floor_needs_collision)
	var ceiling_mesh: MeshInstance3D = _box(parent, "%s_Ceiling" % prefix, Vector3(cx, cy + WALL_H - 0.04, ROOM_Z),
		Vector3(room_w - 0.10, 0.08, ROOM_DEPTH), WHITE)
	# Camera occluder: the ceiling slab is visual-only (the floor band above carries the
	# structure), so without this the indoor camera rises straight through it.
	var ceiling_shape: BoxShape3D = BoxShape3D.new()
	ceiling_shape.size = Vector3(room_w - 0.10, 0.08, ROOM_DEPTH)
	FollowCamera3D.register_occluder(
		parent, ceiling_mesh, ceiling_shape,
		Transform3D(Basis.IDENTITY, Vector3(cx, cy + WALL_H - 0.04, ROOM_Z))
	)
	# Rear wall with two real window openings (sill 0.95 m, head 2.25 m). The
	# remaining sill wall, header and three piers keep the structure and its
	# collision continuous; no column is cut.
	var rear_sill_h: float = 0.95
	var rear_head_y: float = 2.25
	var rear_open_w: float = 2.40
	var rear_mid_gap: float = 0.30
	var rear_strip_w: float = (room_w - rear_open_w * 2.0 - rear_mid_gap) * 0.5
	_box(parent, "%s_RearSill" % prefix, Vector3(cx, cy + rear_sill_h * 0.5, -6.0),
		Vector3(room_w, rear_sill_h, WALL_T), CREAM, body, true)
	_box(parent, "%s_RearHeader" % prefix, Vector3(cx, cy + (rear_head_y + WALL_H) * 0.5, -6.0),
		Vector3(room_w, WALL_H - rear_head_y, WALL_T), CREAM, body, true)
	var strip_centres: Array[float] = [
		cx - room_w * 0.5 + rear_strip_w * 0.5, cx, cx + room_w * 0.5 - rear_strip_w * 0.5]
	for i: int in 3:
		_box(parent, "%s_RearPier_%d" % [prefix, i],
			Vector3(strip_centres[i], cy + (rear_sill_h + rear_head_y) * 0.5, -6.0),
			Vector3(rear_strip_w, rear_head_y - rear_sill_h, WALL_T), CREAM, body, true)
	for i: int in 2:
		var wx: float = cx + (float(i) * 2.0 - 1.0) * (rear_mid_gap * 0.5 + rear_open_w * 0.5)
		_window(parent, "%s_Window_Rear_%d" % [prefix, i],
			Vector3(wx, cy + (rear_sill_h + rear_head_y) * 0.5, -6.0),
			rear_open_w, rear_head_y - rear_sill_h, 0.0, 4)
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
		# S1: one centred front window per classroom; the side piers stay blank.
		if w > 0.75 and i == 1:
			var module_w: float = minf(2.40, w - 0.20)
			_window(parent, "%s_Window_%d" % [prefix, i],
				Vector3(px, cy + 1.70, FRONT_Z + 0.15), module_w, 1.60, 0.0, 2)
	for i: int in 2:
		var dx: float = d1 if i == 0 else d2
		_box(parent, "%s_Lintel_%d" % [prefix, i],
			Vector3(dx, cy + (DOOR_H + WALL_H) * 0.5, FRONT_Z),
			Vector3(DOOR_W, WALL_H - DOOR_H, WALL_T), CREAM, body, true)
		# The centred front window sits BETWEEN the pair: the left door (i=0) folds
		# left onto its blank outer pier, the right door (i=1) hinges right and
		# folds right -- neither leaf ever crosses the window.
		_classroom_door(parent, "%s_Door_%d" % [prefix, i], Vector3(dx, cy, FRONT_Z), 0.0, i == 1)
	_furniture(parent, body, prefix, cx, cy, room_w, theme)


static func _roof(parent: Node3D, roof_name: String, width: float, floors: int, room_w: float) -> void:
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

	# Long-span pre-painted metal roofing finish. The slope quads above are kept
	# exactly as authored, so the silhouette, footprint and eave elevations do not
	# change; ribs, ridge cap, flashing, fascia, soffit, gutters and downspouts are
	# added on top of them.
	var sheet_mat: StandardMaterial3D = _furniture_material(FOAM_GREEN, 0.62, 0.0)
	var sheet_edge: StandardMaterial3D = _furniture_material(FOAM_GREEN_DARK, 0.60, 0.0)
	var fascia_mat: StandardMaterial3D = _furniture_material(Color(0.91, 0.88, 0.77), 0.80)
	var gutter_mat: StandardMaterial3D = _furniture_material(FOAM_GREEN_DARK, 0.55, 0.0)
	_roof_ribs(parent, "%s_Ribs_L" % roof_name, roof_hw, ridge_y, eave_y, eave_l, sheet_mat)
	_roof_ribs(parent, "%s_Ribs_R" % roof_name, roof_hw, ridge_y, eave_y, eave_r, sheet_mat)
	_roof_ridge_cap(parent, "%s_RidgeCap" % roof_name, roof_hw, ridge_y, pitch_deg, sheet_mat, sheet_edge)
	for side: float in [-1.0, 1.0]:
		var ez: float = eave_l if side < 0.0 else eave_r
		_roof_eave_finish(parent, roof_name, side, roof_hw, eave_y, ez, sheet_edge, fascia_mat, gutter_mat)
	# Two downspouts on the rear eave, on the partition lines so they clear doors,
	# windows, walkways and the stair bays.
	var spout_dx: float = width * 0.5 - room_w
	for i: int in 2:
		_roof_downspout(parent, "%s_Downspout_%d" % [roof_name, i],
			float(i * 2 - 1) * spout_dx, eave_y, eave_l, gutter_mat)

	# Triangular gable ends at both X ends, filling the full roof profile.
	for end_side in [-1.0, 1.0]:
		var ex: float = end_side * roof_hw
		_gable_end(parent, "%s_Gable_%d" % [roof_name, int(end_side)],
			ex, eave_y, ridge_y, eave_l, eave_r, ridge_z, FOAM_GREEN_DARK)
		# Gable fascia/trim along the two sloping edges for a clean school-roof outline.
		_gable_trim(parent, "%s_GableTrim_%d" % [roof_name, int(end_side)],
			ex, eave_y, ridge_y, eave_l, eave_r, ridge_z, DOOR_GREEN)


## Corrugated long-span sheet layer on one roof slope. The whole rib run is one
## ArrayMesh with per-face normals, so the trapezoidal profile shades as raised
## metal (bright pan, shaded shoulder, bright crown) instead of a flat tinted plane.
static func _roof_ribs(parent: Node3D, rib_name: String, roof_hw: float, ridge_y: float,
		eave_y: float, eave_z: float, material: StandardMaterial3D) -> void:
	var half_span: float = absf(eave_z)
	var side: float = signf(eave_z)
	var up_normal: Vector3 = Vector3(0.0, half_span, side * (ridge_y - eave_y)).normalized()
	var period: float = 0.30
	# Trapezoidal long-span profile: flat pan, rising shoulder, crown, falling shoulder.
	var fractions: Array[float] = [0.0, 0.15, 0.20, 0.25, 0.30]
	var offsets: Array[float] = [0.003, 0.003, ROOF_RIB_H, ROOF_RIB_H, 0.003]
	var start_x: float = -roof_hw + 0.05
	var end_x: float = roof_hw - 0.05
	var xs: Array[float] = []
	var os: Array[float] = []
	var last_x: float = -INF
	var k: int = int(floor(start_x / period)) - 1
	while true:
		var base: float = float(k) * period
		for i: int in 5:
			var px: float = base + fractions[i]
			if px < start_x or px > end_x or px - last_x < 0.001:
				continue
			xs.append(px)
			os.append(offsets[i])
			last_x = px
		k += 1
		if base > end_x:
			break
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(1, xs.size()):
		var a: Vector3 = _slope_point(xs[i - 1], 0.01, ridge_y, eave_y, eave_z) + up_normal * os[i - 1]
		var b: Vector3 = _slope_point(xs[i], 0.01, ridge_y, eave_y, eave_z) + up_normal * os[i]
		var c: Vector3 = _slope_point(xs[i], 0.995, ridge_y, eave_y, eave_z) + up_normal * os[i]
		var d: Vector3 = _slope_point(xs[i - 1], 0.995, ridge_y, eave_y, eave_z) + up_normal * os[i - 1]
		var face_normal: Vector3 = (b - a).cross(d - a).normalized()
		if face_normal.dot(up_normal) < 0.0:
			face_normal = -face_normal
		st.set_normal(face_normal)
		# UVs and tangents keep this sheet's vertex format identical to the box
		# meshes it shares a material with, so the static batcher merges it intact.
		for pair: Array in [[a, xs[i - 1]], [b, xs[i]], [c, xs[i]],
				[a, xs[i - 1]], [c, xs[i]], [d, xs[i - 1]]]:
			var v: Vector3 = pair[0] as Vector3
			st.set_uv(Vector2(float(pair[1]) / period, clampf((v.z - eave_z * 0.0) / eave_z, 0.0, 1.0)))
			st.add_vertex(v)
	st.generate_tangents()
	# Index the sheet: the batcher merges it with indexed box meshes, and a
	# non-indexed source would contribute vertices with no triangles.
	st.index()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = rib_name
	instance.mesh = st.commit()
	instance.material_override = material
	parent.add_child(instance)


static func _slope_point(x: float, t: float, ridge_y: float, eave_y: float, eave_z: float) -> Vector3:
	return Vector3(x, lerpf(ridge_y, eave_y, t), lerpf(0.0, eave_z, t))


## Ridge cap: two overlapping strips following both slopes, closed at each end.
static func _roof_ridge_cap(parent: Node3D, cap_name: String, roof_hw: float, ridge_y: float,
		pitch_deg: float, material: StandardMaterial3D, edge: StandardMaterial3D) -> void:
	var angle: float = deg_to_rad(pitch_deg)
	var run: float = 0.46
	var thick: float = 0.05
	for s: float in [-1.0, 1.0]:
		var normal: Vector3 = Vector3(0.0, cos(angle), s * sin(angle))
		var mid: Vector3 = Vector3(0.0, ridge_y + 0.15 - run * tan(angle) * 0.5, s * run * 0.5)
		var centre: Vector3 = mid - normal * (thick * 0.5)
		_fbox(parent, "%s_%d" % [cap_name, int(s)], centre,
			Vector3(roof_hw * 2.0 + 0.10, thick, run / cos(angle)), material,
			Vector3(s * angle, 0.0, 0.0))
	for ex: float in [-1.0, 1.0]:
		_fbox(parent, "%s_End_%d" % [cap_name, int(ex)],
			Vector3(ex * (roof_hw + 0.04), ridge_y + 0.02, 0.0),
			Vector3(0.06, 0.14, 0.34), edge)


## Eave flashing, fibre-cement fascia, finished soffit, gutter and brackets.
static func _roof_eave_finish(parent: Node3D, roof_name: String, side: float, roof_hw: float,
		eave_y: float, ez: float, flashing: StandardMaterial3D,
		fascia: StandardMaterial3D, gutter: StandardMaterial3D) -> void:
	var tag: String = "%s_%d" % [roof_name, int(side)]
	_fbox(parent, "%s_EaveFlashing" % tag, Vector3(0.0, eave_y + 0.01, ez + side * 0.03),
		Vector3(roof_hw * 2.0 + 0.06, 0.06, 0.16), flashing)
	_fbox(parent, "%s_FasciaBoard" % tag, Vector3(0.0, eave_y - 0.17, ez + side * 0.01),
		Vector3(roof_hw * 2.0 + 0.06, 0.30, 0.04), fascia)
	_fbox(parent, "%s_Soffit" % tag, Vector3(0.0, eave_y - 0.33, ez - side * 0.225),
		Vector3(roof_hw * 2.0, 0.02, 0.45), fascia)
	var gutter_z: float = ez + side * 0.10
	_fbox(parent, "%s_Gutter" % tag, Vector3(0.0, eave_y - 0.13, gutter_z),
		Vector3(roof_hw * 2.0 - 0.10, 0.02, 0.16), gutter)
	_fbox(parent, "%s_GutterFront" % tag, Vector3(0.0, eave_y - 0.08, gutter_z + side * 0.08),
		Vector3(roof_hw * 2.0 - 0.10, 0.10, 0.02), gutter)
	_fbox(parent, "%s_GutterBack" % tag, Vector3(0.0, eave_y - 0.08, gutter_z - side * 0.08),
		Vector3(roof_hw * 2.0, 0.10, 0.02), gutter)
	for ex: float in [-1.0, 1.0]:
		_fbox(parent, "%s_GutterCap_%d" % [tag, int(ex)],
			Vector3(ex * (roof_hw - 0.05), eave_y - 0.08, gutter_z),
			Vector3(0.02, 0.10, 0.18), gutter)
	var supports: int = maxi(2, int(roof_hw * 2.0 / 3.5))
	for i: int in supports:
		var sx: float = -roof_hw + 0.5 + float(i) * ((roof_hw * 2.0 - 1.0) / float(maxi(1, supports - 1)))
		_fbox(parent, "%s_GutterBracket_%d" % [tag, i],
			Vector3(sx, eave_y - 0.19, gutter_z), Vector3(0.03, 0.10, 0.20), gutter)


## Vertical rainwater pipe attached to the wall under the rear gutter.
static func _roof_downspout(parent: Node3D, name: String, x: float, eave_y: float,
		eave_z: float, material: StandardMaterial3D) -> void:
	var pipe_z: float = eave_z + 0.58
	var top_y: float = eave_y - 0.30
	var bottom_y: float = 0.12
	_tube(parent, name + "_Pipe", Vector3(x, (top_y + bottom_y) * 0.5, pipe_z),
		0.045, top_y - bottom_y, material)
	_fbox(parent, name + "_Outlet", Vector3(x, eave_y - 0.13, eave_z - 0.08),
		Vector3(0.12, 0.08, 0.12), material)
	_fbox(parent, name + "_Leader", Vector3(x, eave_y - 0.215, (eave_z - 0.02 + pipe_z) * 0.5),
		Vector3(0.10, 0.08, absf(pipe_z - (eave_z - 0.02)) + 0.10), material, Vector3(0.25, 0.0, 0.0))
	for by: float in [1.2, maxf(2.2, top_y * 0.6)]:
		_fbox(parent, "%s_Bracket_%d" % [name, int(by * 10.0)],
			Vector3(x, by, pipe_z + 0.09), Vector3(0.05, 0.05, 0.18), material)
	_fbox(parent, name + "_Shoe", Vector3(x, 0.10, pipe_z + 0.05),
		Vector3(0.12, 0.08, 0.16), material, Vector3(-0.35, 0.0, 0.0))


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
	# Camera occluder: the slope prism (top + underside) on the camera-only layer, so the
	# follow camera fades this roof instead of sitting behind it inside a classroom.
	var slope_points := PackedVector3Array()
	for v: Vector3 in quad:
		slope_points.append(v)
	for v: Vector3 in b:
		slope_points.append(v)
	var slope_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	slope_shape.points = slope_points
	FollowCamera3D.register_occluder(parent, mi, slope_shape, Transform3D.IDENTITY)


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
	# Camera occluder, same reasoning as the roof slopes: the gable prism above the
	# ceiling plane can sit between an indoor camera and the learner.
	var gable_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	gable_shape.points = PackedVector3Array([p0, p1, p2, q0, q1, q2])
	FollowCamera3D.register_occluder(parent, mi, gable_shape, Transform3D.IDENTITY)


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


## One continuous concrete flight: a solid stepped mass down to the ground, so
## there is no seam between steps and no open triangular void underneath. A
## convex wedge collider follows the walking line and blocks the under-stair
## space without touching the treads. Built in a canonical frame (start at
## z=0, rising toward -Z) and placed with `yaw`/`z_start` to match the flight.
static func _stair_flight_mass(
	parent: Node3D, body: StaticBody3D, name: String, x_centre: float, z_start: float,
	width: float, run: float, risers: int, y_start: float, y_end: float, yaw: float,
	material: StandardMaterial3D
) -> void:
	var root: Node3D = Node3D.new()
	root.name = name
	root.position = Vector3(x_centre, 0.0, z_start)
	root.rotation.y = yaw
	parent.add_child(root)
	var tread: float = run / float(risers)
	var riser_h: float = (y_end - y_start) / float(risers)
	var half_w: float = width * 0.5
	# Stepped profile in (z, y), low end first.
	var profile: Array[Vector2] = [Vector2(0.0, 0.0)]
	for i: int in risers:
		var z: float = -float(i) * tread
		var y: float = y_start + float(i + 1) * riser_h
		profile.append(Vector2(z, y))
		profile.append(Vector2(z - tread, y))
	profile.append(Vector2(-run, 0.0))
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Perimeter faces: risers, nosing chamfers, treads and the rear face.
	for i: int in range(0, profile.size() - 1):
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var delta: Vector2 = q - p
		if delta.length_squared() < 0.000001:
			continue
		var normal2: Vector2 = Vector2(delta.y, -delta.x).normalized()
		var n: Vector3 = Vector3(0.0, normal2.x, normal2.y)
		_st_quad(st, Vector3(-half_w, p.y, p.x), Vector3(half_w, p.y, p.x),
			Vector3(half_w, q.y, q.x), Vector3(-half_w, q.y, q.x), n)
	_st_quad(st, Vector3(-half_w, 0.0, 0.0), Vector3(half_w, 0.0, 0.0),
		Vector3(half_w, 0.0, -run), Vector3(-half_w, 0.0, -run), Vector3.DOWN)
	# Side caps: the mass is star-shaped from the bottom start corner, so a fan
	# from that corner triangulates each side exactly.
	for side: float in [-1.0, 1.0]:
		var x: float = side * half_w
		var n_side: Vector3 = Vector3(side, 0.0, 0.0)
		for i: int in range(1, profile.size() - 1):
			_st_tri(st, Vector3(x, 0.0, 0.0), Vector3(x, profile[i].y, profile[i].x),
				Vector3(x, profile[i + 1].y, profile[i + 1].x), n_side)
	st.generate_tangents()
	st.index()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = name + "_Mass"
	instance.mesh = st.commit()
	instance.material_override = material
	root.add_child(instance)
	# Measured profile exposed for the school regression test.
	root.set_meta("risers", risers)
	root.set_meta("tread_depth", tread)
	root.set_meta("riser_height", riser_h)
	root.set_meta("flight_run", run)


## One matte-concrete box for the staircase's ramps, landings, platform and support.
static func _concrete_box(parent: Node3D, name: String, centre: Vector3, size: Vector3,
		body: StaticBody3D = null, collide: bool = false, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _box(parent, name, centre, size, CONCRETE, body, collide, rot, _matte_concrete())


## One convex wedge fills the whole under-stair triangle of a bay: its top is the
## lower walking envelope (F1 ramp, then the rear landing), its base the ground, and
## it spans the full bay width. A single convex solid leaves no pocket for the player
## to be squeezed into, unlike separate per-flight wedges.
static func _stair_under_wedge(parent: Node3D, body: StaticBody3D, name: String,
		bay_cx: float, bay_w: float, rise: float, z_low: float, z_high: float) -> void:
	var half_w: float = bay_w * 0.5 + 0.05
	var points: PackedVector3Array = PackedVector3Array()
	for side: float in [-1.0, 1.0]:
		var x: float = bay_cx + side * half_w
		points.append(Vector3(x, 0.0, z_low))
		points.append(Vector3(x, 0.0, z_high))
		points.append(Vector3(x, rise, z_high))
		points.append(Vector3(x, rise, 0.0))
	var wedge: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	wedge.points = points
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.name = name
	collider.shape = wedge
	body.add_child(collider)


static func _st_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.set_uv(Vector2(v.x, v.z))
		st.add_vertex(v)


static func _st_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(v.x, v.z))
		st.add_vertex(v)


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
	# Ramp collision ends at the flight endpoints, with one asymmetry: F1's surface
	# meets both floors at its endpoints, but F2's walk line is anchored 0.12 m above
	# the flight-mass line (upper_top vs rise*2), so at the mid landing it would end
	# in a 0.12 m step face. Extending F2's box 0.27 m back down-slope (centre shifted
	# half that, top end unchanged) brings its surface exactly to landing level at
	# z=1.16, flush. The old blanket +0.30 extension instead raised a lip above the
	# landings at the other ends; the under-wedge top is coplanar with each ramp and
	# already ends at the endpoints, so no extension is needed anywhere else.
	var ramp_len: float = rail_len
	var ramp_len2: float = rail_len2 + 0.27
	var run_half_rise: float = run * 0.5 * tan(slope)
	var run2_half_rise: float = run2 * 0.5 * tan(slope2)
	var half_t: float = 0.05 * cos(slope)
	var half_t2: float = 0.05 * cos(slope2)
	var land_z: float = z1 - 0.70           # intermediate landing centre
	var upper_top: float = floor_y + 0.12   # matches corridor collision top

	# A. Ground entrance platform: inner edge butt-joins the ground corridor's end
	# edge (total_w/2), no trench between. Its top stays one player snap-step
	# (0.10 m) below the corridor top so terrain-level walkers step straight on.
	_concrete_box(parent, "%s_GroundPlatform" % pfx, Vector3(bay_cx - s * 0.35, 0.05, z0 + 0.50),
		Vector3(flight_w + 1.10, 0.10, 1.60), body, true)

	# B. First flight: one continuous concrete mass from the ground to the rear
	# landing -- no seams between steps and no open void underneath.
	_stair_flight_mass(parent, body, "%s_F1" % pfx, outer_x, z0, flight_w, run, risers,
		0.0, rise, 0.0, _matte_concrete())
	# Continuous walkable collision surface, rotated around X (flight runs along local Z).
	var r1: MeshInstance3D = _concrete_box(parent, "%s_F1_Ramp" % pfx,
		Vector3(outer_x, rise - run_half_rise - half_t, (z0 + z1) * 0.5),
		Vector3(flight_w, 0.10, ramp_len), body, true, Vector3(slope, 0.0, 0.0))
	r1.visible = false

	# C. Intermediate horizontal landing (the 180-degree turn).
	_concrete_box(parent, "%s_MidLanding" % pfx, Vector3(bay_cx, rise - 0.06, land_z),
		Vector3(bay_w, 0.12, 1.40), body, true)
	# Solid support under the rear landing (visual; the bay wedge below closes it).
	_concrete_box(parent, "%s_MidSupport" % pfx, Vector3(bay_cx, (rise - 0.12) * 0.5, land_z),
		Vector3(bay_w, rise - 0.12, 1.40))
	# One convex wedge across the whole bay fills the under-stair volume up to the
	# lower walking envelope. No pockets between flights, wall or landing remain.
	_stair_under_wedge(parent, body, pfx + "_UnderWedge", bay_cx, bay_w, rise, z0, z1)
	# Close the 0.20 m slot between the two flights. The capsule cannot fit, but it
	# could partially enter and wedge; this filler is hidden inside the stairwell and
	# starts clear of the rear-landing crossing.
	_collider(body, pfx + "_FlightSlot", Vector3(bay_cx, 1.30, 3.50),
		Vector3(0.20, 2.60, 3.00))
	# Wall-side barrier: the strip between the building end wall and the exposed
	# triangular side of F2 is narrower than the capsule, so without this the
	# player could hug the wall with his capsule inside the concrete side. It runs
	# the flight length but stops 0.40 m short of the upper landing: at full length
	# its top-front corner (top exactly at landing level, z=5.0) sat in the
	# corridor-exit path and stopped the capsule dead at the seam. The remaining
	# 0.40 m of the strip is beside the top of F2, where the capsule is already
	# kept out by the UnderF2 wedge side face, so no pocket opens.
	_collider(body, pfx + "_UnderSideBarrier", Vector3(bay_cx - s * 1.365, 1.86, 3.00),
		Vector3(0.17, 3.72, 3.20))

	# D. Second flight: the same continuous mass, rotated 180 degrees so it rises
	# from the rear landing back toward the corridor.
	_stair_flight_mass(parent, body, "%s_F2" % pfx, inner_x, z1, flight_w, run2, risers,
		rise, rise * 2.0, PI, _matte_concrete())
	var r2: MeshInstance3D = _concrete_box(parent, "%s_F2_Ramp" % pfx,
		Vector3(inner_x, upper_top - run2_half_rise - half_t2 - 0.06, (z1 + z_top) * 0.5 - 0.12),
		Vector3(flight_w, 0.10, ramp_len2), body, true, Vector3(-slope2, 0.0, 0.0))
	r2.visible = false
	# Under-F2 enclosure. The space between the lower envelope and the second
	# flight was reachable from the rear landing; this fills it solid. It overlaps
	# the lower bay wedge on purpose, so no pocket exists between them.
	var f2_points: PackedVector3Array = PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		var x: float = inner_x + sx * 0.6
		f2_points.append(Vector3(x, 0.0, z1))
		f2_points.append(Vector3(x, 0.0, z_top))
		f2_points.append(Vector3(x, rise * 2.0, z_top))
		f2_points.append(Vector3(x, rise, z1))
	var f2_shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	f2_shape.points = f2_points
	var f2_col: CollisionShape3D = CollisionShape3D.new()
	f2_col.name = pfx + "_UnderF2Collision"
	f2_col.shape = f2_shape
	body.add_child(f2_col)

	# E/F. Upper landing begins exactly at the ramp top (z=5.0) and butt-joins the
	# corridor slab edge (trimmed to the flight's inner edge in _building), so the
	# finished floors meet flush with no overlap, gap, or coplanar z-fighting.
	# Widened to a usable landing matching the depth/apron of a school stair bay.
	# Depth 3.45 carries the front edge to building-local z=5.2 — flush with the
	# corridor front and the front-rail corner — instead of stopping 1.05 m short
	# at z=4.15. The extension stays clear of both flight lanes (z <= 1.75 in
	# building space), so the stairwell opening is unchanged.
	var landing_depth: float = 3.45
	var top_z: float = z_top + landing_depth * 0.5
	# Cut the outer side at the flight-2 guide line (the handrail's projected
	# boundary, inner_x + s*0.72 in stair-local space): the section beyond it
	# (building-local x 12.07..13.20) sat outside the stair guide as an
	# unusable overhang. The retained floor spans the corridor seam edge
	# (stair-local bay_cx - s*1.35; building total_w/2+0.20 after the root's
	# +s*0.05 offset) to the guide line — width 1.37 m, covering flight 2's
	# lane (building x 10.75..11.95) and the full corridor connection. Its
	# 0.23 m thickness puts its underside flush with the upper slab/corridor
	# underside (floor_y-0.11) while the top stays at floor_y+0.12.
	var landing_seam_x: float = bay_cx - s * 1.35
	var landing_cut_x: float = inner_x + s * 0.72
	var landing_width: float = absf(landing_cut_x - landing_seam_x)
	var landing_centre_x: float = (landing_seam_x + landing_cut_x) * 0.5
	_concrete_box(parent, "%s_TopLanding" % pfx, Vector3(landing_centre_x, upper_top - 0.115, top_z),
		Vector3(landing_width, 0.23, landing_depth), body, true)

	# G. Handrails calculated from the real flight endpoints, plus balusters and landing guards.
	var rail_x1: float = outer_x + s * 0.72
	var rail_x2: float = inner_x + s * 0.72   # original accepted side (divider edge of flight 2)
	var f1_rail_z0: float = z1                # exact lower flight boundary
	_box(parent, "%s_F1_Handrail" % pfx,
		Vector3(rail_x1, rise * 0.5 + 1.05, (z0 + z1) * 0.5),
		Vector3(0.08, 0.08, rail_len), RAIL_GREEN, body, true, Vector3(slope, 0.0, 0.0))
	var f2_rail_mesh: MeshInstance3D = _box(parent, "%s_F2_Handrail" % pfx,
		Vector3(rail_x2, rise + rise * 0.5 + 1.05, (z1 + z_top) * 0.5),
		Vector3(0.08, 0.08, rail_len2), RAIL_GREEN, body, true, Vector3(-slope2, 0.0, 0.0))
	# Collision-only retreat of F2's low end (visual rail unchanged): the rail's bottom
	# end corner sits in the mid-landing crossing path, where a capsule walking across
	# the landing catches it with its front and stops. Shortening the COLLISION box by
	# 0.30 m up-slope (centre shifted half that toward the top end) moves the corner —
	# now backed by the F2 terminal post below — clear of the crossing capsule's front.
	var f2_rail_shape: CollisionShape3D = body.get_node_or_null(
		f2_rail_mesh.name + "_Col") as CollisionShape3D
	if f2_rail_shape != null and f2_rail_shape.shape is BoxShape3D:
		var f2_rail_box: BoxShape3D = f2_rail_shape.shape as BoxShape3D
		f2_rail_box.size.z = rail_len2 - 0.30
		# +0.03 sideways as well: at the exact face plane the hug-divide capsule edge
		# grazes the shortened end corner and can jam against it plus the ramp surface
		# (observed on one bay only — a mirror-marginal contact). 3 cm of clearance
		# removes the graze; the capsule still stops 3 cm inside the visible rail.
		f2_rail_shape.position += Vector3(s * 0.03, 0.15 * sin(slope2), 0.15 * cos(slope2))
	for i: int in 4:
		var t: float = 0.15 + float(i) * 0.2333
		_box(parent, "%s_F1_Baluster_%d" % [pfx, i],
			Vector3(rail_x1, t * rise + 0.525, z0 - t * run),
			Vector3(0.06, 1.05, 0.06), RAIL_GREEN, body, true)
		_box(parent, "%s_F2_Baluster_%d" % [pfx, i],
			Vector3(rail_x2, rise + t * rise + 0.525, z1 + t * run2),
			Vector3(0.06, 1.05, 0.06), RAIL_GREEN, body, true)
	# Terminal posts under each handrail's low end (collision only, on the rail's own
	# centreline so the capsule face is unchanged). Without them the rail box ends
	# in mid-air beside the walking line, and its bottom end corner sits exactly on
	# the hug-rail capsule's surface: approaching along the rail (F1 entry) or
	# crossing the lane at the landing (F2 foot) wedges the capsule against that
	# corner instead of sliding along the rail. The post internalises the corner
	# into a continuous vertical face the capsule slides along, the same detail the
	# landing guards already use at their ends (TopJunctionPost, MidSidePost).
	_collider(body, pfx + "_F1_RailPost", Vector3(rail_x1, 0.51, z0), Vector3(0.08, 1.02, 0.08))
	# F2's post backs the retreated collision end (see above), standing on the landing:
	# top meets the shortened rail underside, base meets the mid landing (rise).
	var f2_post_top: float = rise + 0.30 * sin(slope2) + 1.03
	_collider(body, pfx + "_F2_RailPost",
		Vector3(rail_x2 + s * 0.03, (rise + f2_post_top) * 0.5, z1 + 0.30 * cos(slope2)),
		Vector3(0.08, f2_post_top - rise, 0.08))
	# Landing guards: rear edges and exposed outer side, connected to the flight rails.
	var mid_guard_z: float = land_z - 0.70
	# Front guard centreline sits 0.05 inside the extended front edge
	# (building-local z=5.15), collinear with the corridor front rail.
	var top_guard_z: float = z_top + landing_depth - 0.05
	_box(parent, "%s_MidGuard" % pfx, Vector3(bay_cx, rise + 1.05, mid_guard_z),
		Vector3(bay_w, 0.08, 0.08), RAIL_GREEN, body, true)
	_box(parent, "%s_MidSideGuard" % pfx,
		Vector3(rail_x1, rise + 1.05, (mid_guard_z + f1_rail_z0) * 0.5),
		Vector3(0.08, 0.08, f1_rail_z0 - mid_guard_z), RAIL_GREEN, body, true)
	# Front guard on the retained landing's front edge (seam-to-guide width),
	# continuing the corridor front rail line outward from the corner post.
	_box(parent, "%s_TopGuard" % pfx, Vector3(landing_centre_x, upper_top + 1.03, top_guard_z),
		Vector3(landing_width, 0.08, 0.08), RAIL_GREEN, body, true)
	# Continue flight 2's divider handrail line across the landing to the front
	# guard: this closes the stairwell side of the landing while leaving the
	# west portion and corridor exit open. Posts tie both ends into the landing.
	# Side guard runs on the guide line itself (rail_x2), so the corner post
	# centres exactly beneath the front/side guard junction at the cut edge.
	_box(parent, "%s_TopSideGuard" % pfx,
		Vector3(rail_x2, upper_top + 1.03, (z_top + top_guard_z) * 0.5),
		Vector3(0.08, 0.08, top_guard_z - z_top), RAIL_GREEN, body, true)
	_box(parent, "%s_TopSidePost" % pfx, Vector3(rail_x2, upper_top + 0.515, top_guard_z),
		Vector3(0.08, 1.03, 0.08), RAIL_GREEN, body, true)
	_box(parent, "%s_TopJunctionPost" % pfx, Vector3(rail_x2, upper_top + 0.515, z_top),
		Vector3(0.08, 1.03, 0.08), RAIL_GREEN, body, true)
	# Intermediate vertical posts (visual only, matching existing post size):
	# two along the side guard (quarter points i=1 and i=3; the exact
	# mid-span position is left clear so no post sits mid-guard), and one
	# mid-span on the mid-landing side guard. The front guard's corner posts
	# (corridor corner post and TopSidePost above) remain its only verticals.
	for i: int in [1, 3]:
		var pz: float = z_top + (top_guard_z - z_top) * float(i) / 4.0
		_box(parent, "%s_TopSideBaluster_%d" % [pfx, i],
			Vector3(rail_x2, upper_top + 0.515, pz), Vector3(0.08, 1.03, 0.08), RAIL_GREEN, body, true)
	_box(parent, "%s_MidSidePost" % pfx,
		Vector3(rail_x1, rise + 0.525, (mid_guard_z + f1_rail_z0) * 0.5),
		Vector3(0.08, 1.05, 0.08), RAIL_GREEN, body, true)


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
	# The -X end wall stays a single solid slab. The exposed +X end wall is
	# NOT generated here: the floor loop below constructs it per storey
	# (sill band, lintel band, piers and windows in the wall plane, with
	# collision backing), matching how _room generates front/rear walls.
	# A single full-height slab + one applied window read as a blank rear
	# wall from the approach side and hidden most of the end classroom.
	# The -X end wall runs to the upper wall head: `WALL_H * floors` stopped 0.30 m
	# short on the second storey, leaving an open strip under the roof on that end.
	var end_wall_h: float = float(floors - 1) * FLOOR_H + WALL_H
	_box(wrapper, "%s_EndWall_-1" % prefix,
		Vector3(-total_w * 0.5, end_wall_h * 0.5, -2.0),
		Vector3(WALL_T, end_wall_h, 8.2), CREAM, body, true)
	for floor: int in floors:
		var fy: float = float(floor) * FLOOR_H
		var corridor_extra: float = 1.00 if floor > 0 else 0.0
		# Corridor ends at the end flights' inner edge (total_w/2 + 0.20): the slab
		# must not overhang flight 2's headspace, and the stair landing butt-joins
		# this edge. The rear edge meets the room floors' front edge on the ground
		# floor (z=2.0, no threshold trench) and the upper room floors (z=1.2); the
		# front edge (z=5.2) is shared so slab, canopy and corridor stay aligned.
		var stair_overlap: float = 0.40 if floor > 0 else 0.0
		var corridor_front_z: float = 5.20
		var corridor_rear_z: float = 2.00 if floor == 0 else corridor_front_z - (3.0 + corridor_extra)
		var corridor_depth: float = corridor_front_z - corridor_rear_z
		var corridor_centre_z: float = (corridor_front_z + corridor_rear_z) * 0.5
		# Upper corridor is a full structural strip: finished top fy+0.12 with its
		# underside flush with the upper slab underside (fy-0.11), unlike the thin
		# ground-floor finish slab whose top is also fy+0.12.
		var corridor_thickness: float = 0.23 if floor > 0 else 0.12
		var corridor_centre_y: float = fy + 0.12 - corridor_thickness * 0.5
		if floor > 0:
			# Structural upper slab under the classrooms only, rear edge flush with
			# the rear wall and front edge butt-joining the corridor strip at its
			# rear edge — one continuous underside, no overlapping coplanar faces.
			# Stair bays sit outside this slab in X, so there is no slab over a
			# climber's head.
			var slab_depth: float = corridor_rear_z + 6.10
			var slab_centre_z: float = (corridor_rear_z - 6.10) * 0.5
			_box(wrapper, "%s_UpperSlab_%d" % [prefix, floor], Vector3(0.0, fy, slab_centre_z),
				Vector3(total_w, 0.22, slab_depth), CONCRETE, body, true)
			# Inter-floor beam. The 0.30 m strip between the storey wall heads and the
			# slab underside was open on both long facades (covered in front only by
			# the non-colliding canopy, and fully visible at the rear).
			var band_bottom: float = float(floor - 1) * FLOOR_H + WALL_H
			var band_top: float = fy - 0.11
			for side_z: float in [-6.0, 2.0]:
				_box(wrapper, "%s_FloorBand_%d_%d" % [prefix, floor, int(side_z)],
					Vector3(0.0, (band_bottom + band_top) * 0.5, side_z),
					Vector3(total_w, band_top - band_bottom, WALL_T), CREAM, body, true)
		for i: int in count:
			var cx: float = -total_w * 0.5 + room_w * (float(i) + 0.5)
			var room_name: String = "%s_%d_F%d" % [prefix, i, floor]
			_room(wrapper, body, room_name, cx, fy, room_w, themes[i])
			var label: String = names[i] if floors == 1 else "%s / F%d" % [names[i], floor + 1]
			_sign(wrapper, label, Vector3(cx, fy + 2.85, FRONT_Z + 0.18), room_w * 0.82, 0.46)
		# The +X end walls of A and B are plain exterior walls beside the stair
		# landings. A previously carried the GRADE 3 front facade here, which put
		# green door leaves and glazed window assemblies on the wall facing the
		# exterior staircase; B carried the generic two-window end wall. Both are
		# one continuous cream wall now, like the -X end wall above.
		if prefix == "A" or prefix == "B":
			var solid_end_x: float = total_w * 0.5
			var solid_bottom: float = fy if floor == 0 else fy - (FLOOR_H - WALL_H)
			var solid_mesh: MeshInstance3D = _box(wrapper, "%s_EndWall1_Solid_%d" % [prefix, floor],
				Vector3(solid_end_x, (solid_bottom + fy + WALL_H) * 0.5, ROOM_Z),
				Vector3(WALL_T, fy + WALL_H - solid_bottom, 8.2), CREAM, body, true)
			# Collision-only trim of the wall's front corner (visual mesh unchanged).
			# The full-depth wall front (building z=2.1) stands right at the stair
			# landing seam: leaving the upper landing toward the corridor, the capsule
			# meets that corner head-on for the first 0.35 m past the F2 top and stops
			# dead (face contact, no slide). Trimming the COLLISION front back to the
			# corridor rear edge on the upper floor (z=1.4), and to the room front line
			# (z=2.0) on the ground floor, keeps the corner out of the exit path; the
			# capsule (r=0.35) is wider than the avatar, so the visible wall is never
			# noticeably clipped. The wall body itself is unchanged.
			var solid_shape: CollisionShape3D = body.get_node_or_null(
				solid_mesh.name + "_Col") as CollisionShape3D
			if solid_shape != null and solid_shape.shape is BoxShape3D:
				var solid_box: BoxShape3D = solid_shape.shape as BoxShape3D
				if floor == 0:
					solid_box.size.z = 8.1
					solid_shape.position.z = -2.05
				else:
					solid_box.size.z = 7.5
					solid_shape.position.z = -2.35
		else:
			# Exposed +X end wall, constructed per storey in the wall plane
			# (replacing the former full-height solid slab and its single
			# applied-on window). Same generation idiom as _room front/rear
			# walls: a sill band below the windows, a lintel band above,
			# piers between/around two windows, and each window seated in its
			# opening facing +X. Window centre/height match the front walls
			# (fy + 1.95, 1.40 high) so the end elevation aligns with the
			# neighbouring classrooms' fenestration. Overall footprint is
			# unchanged: wall plane x = total_w/2, thickness WALL_T, span
			# z -6.1..2.1 (depth 8.2, centre ROOM_Z). Invisible collision
			# backing behind each window keeps the wall solid exactly as the
			# former slab was; the -X end wall above remains a solid slab.
			var end_x: float = total_w * 0.5
			var end_win_h: float = 1.40
			var end_win_cy: float = fy + 1.95
			var end_sill_top: float = end_win_cy - end_win_h * 0.5
			var end_head: float = end_win_cy + end_win_h * 0.5
			# Upper storeys: extend the sill band down over the inter-floor
			# zone (FLOOR_H - WALL_H) so no slit opens between storeys.
			var end_seg_bottom: float = fy if floor == 0 else fy - (FLOOR_H - WALL_H)
			var end_sill_h: float = end_sill_top - end_seg_bottom
			_box(wrapper, "%s_EndWall1_Sill_%d" % [prefix, floor],
				Vector3(end_x, end_seg_bottom + end_sill_h * 0.5, ROOM_Z),
				Vector3(WALL_T, end_sill_h, 8.2), CREAM, body, true)
			_box(wrapper, "%s_EndWall1_Lintel_%d" % [prefix, floor],
				Vector3(end_x, (end_head + fy + WALL_H) * 0.5, ROOM_Z),
				Vector3(WALL_T, fy + WALL_H - end_head, 8.2), CREAM, body, true)
			var end_piers: Array[Vector2] = [
				Vector2(-6.1, -4.9),
				Vector2(-2.3, -1.3),
				Vector2(1.3, 2.1),
			]
			for pi: int in end_piers.size():
				var pspan: Vector2 = end_piers[pi]
				_box(wrapper, "%s_EndWall1_Pier_%d_%d" % [prefix, floor, pi],
					Vector3(end_x, end_win_cy, (pspan.x + pspan.y) * 0.5),
					Vector3(WALL_T, end_win_h, pspan.y - pspan.x), CREAM, body, true)
			var end_wins: Array[Vector2] = [
				Vector2(-4.9, -2.3),
				Vector2(-1.3, 1.3),
			]
			for wi: int in end_wins.size():
				var wspan: Vector2 = end_wins[wi]
				var wz: float = (wspan.x + wspan.y) * 0.5
				var wcol: MeshInstance3D = _box(wrapper, "%s_EndWindowCol_%d_%d" % [prefix, floor, wi],
					Vector3(end_x, end_win_cy, wz),
					Vector3(WALL_T, end_win_h, wspan.y - wspan.x), CREAM, body, true)
				wcol.visible = false
				_window(wrapper, "%s_EndWindow1_%d_%d" % [prefix, floor, wi],
					Vector3(end_x + 0.14, end_win_cy, wz), wspan.y - wspan.x, end_win_h, PI * 0.5)
		_box(wrapper, "%s_Corridor_%d" % [prefix, floor],
			Vector3(0.0, corridor_centre_y, corridor_centre_z),
			Vector3(total_w + stair_overlap, corridor_thickness, corridor_depth), CONCRETE,
			body if floor == 0 else null, floor == 0)
		if floor == 0:
			# Chamfered access threshold. The corridor plinth is 0.12 m above the
			# terrain and the character has no step-up logic, so a 31-degree
			# concrete nose turns the edge into a walkable ramp. Its top face runs
			# from the corridor edge (z=5.2, y=0.12) down to the terrain (z=5.4, y=0).
			var rise: float = 0.12
			var run: float = 0.20
			var angle: float = atan2(rise, run)
			var ramp_len: float = sqrt(rise * rise + run * run)
			var ramp_centre_z: float = corridor_front_z + run * 0.5 - sin(angle) * 0.03
			var ramp_centre_y: float = rise * 0.5 - cos(angle) * 0.03
			_box(wrapper, "%s_CorridorRamp_0" % prefix,
				Vector3(0.0, ramp_centre_y, ramp_centre_z),
				Vector3(total_w + 0.20, 0.06, ramp_len), CONCRETE, body, true,
				Vector3(angle, 0.0, 0.0))
		if floor > 0:
			# Continuous upper corridor collision matching the visible corridor
			# exactly (same centre, thickness and depth), ending at the flights'
			# inner edge so no invisible collision hangs over flight 2's headspace
			# or past the corridor front; the stair landings' collision continues
			# from the seam.
			var corridor_col: MeshInstance3D = _box(wrapper, "%s_CorridorCollision_%d" % [prefix, floor],
				Vector3(0.0, corridor_centre_y, corridor_centre_z),
				Vector3(total_w + stair_overlap, corridor_thickness, corridor_depth),
				CONCRETE, body, true)
			corridor_col.visible = false
		for i: int in range(count + 1):
			# End columns are omitted on two-storey blocks: they would stand at the threshold
			# between the end stair landing and the continuous upper corridor.
			if floors > 1 and (i == 0 or i == count):
				continue
			var px: float = -total_w * 0.5 + room_w * float(i)
			# Upper columns sit just inside the shared corridor front edge (z=5.2);
			# the ground-floor column line is unchanged.
			var column_z: float = 5.00 if floor > 0 else 5.05
			_box(wrapper, "%s_Column_%d_%d" % [prefix, floor, i],
				Vector3(px, fy + WALL_H * 0.5, column_z), Vector3(0.35, WALL_H, 0.35), CONCRETE, body, true)
		# The upper canopy shares the corridor's exact X/Z footprint (ends at the
		# corridor ends, front flush at z=5.2) instead of overhanging it on both
		# axes; the ground-floor canopy is unchanged.
		var canopy_w: float = total_w + (0.40 if floor > 0 else 0.80)
		var canopy_depth: float = 3.20 if floor > 0 else 3.40
		var canopy_z: float = 3.60 if floor > 0 else CORRIDOR_Z
		var canopy_mesh: MeshInstance3D = _box(wrapper, "%s_Canopy_%d" % [prefix, floor], Vector3(0.0, fy + WALL_H + 0.10, canopy_z),
			Vector3(canopy_w, 0.18, canopy_depth), ROOF_GREEN)
		# Camera occluder: the corridor roof is visual-only, and a camera behind/above
		# the corridor frontage looks straight through it at a learner in the doorway.
		var canopy_shape: BoxShape3D = BoxShape3D.new()
		canopy_shape.size = Vector3(canopy_w, 0.18, canopy_depth)
		FollowCamera3D.register_occluder(
			wrapper, canopy_mesh, canopy_shape,
			Transform3D(Basis.IDENTITY, Vector3(0.0, fy + WALL_H + 0.10, canopy_z))
		)
		if floor == floors - 1 and floors > 1:
			# Front rail runs corner to corner (centreline inset 0.05 from the slab
			# ends). The end stair landings now extend flush to this same front
			# edge (z=5.2) and their front guards continue the line outward from
			# the corner posts, so no return rail is needed across the seam and
			# the corridor-to-landing exit stays open along the full frontage.
			var rail_w: float = total_w + stair_overlap - 0.10
			_box(wrapper, "%s_RailTop_%d" % [prefix, floor], Vector3(0.0, fy + 1.15, 5.15),
				Vector3(rail_w, 0.10, 0.10), RAIL_GREEN, body, true)
			_box(wrapper, "%s_RailMid_%d" % [prefix, floor], Vector3(0.0, fy + 0.60, 5.15),
				Vector3(rail_w, 0.08, 0.08), RAIL_GREEN, body, true)
			# Vertical posts at ~0.9 m spacing along the full-length rail,
			# including corner terminal posts.
			var rail_intervals: int = maxi(1, int(round(rail_w / 0.9)))
			for i: int in range(rail_intervals + 1):
				var px: float = -rail_w * 0.5 + float(i) * rail_w / float(rail_intervals)
				_box(wrapper, "%s_RailPost_%d" % [prefix, i],
					Vector3(px, fy + 0.60, 5.15), Vector3(0.09, 1.20, 0.09), RAIL_GREEN, body, true)
	_roof(wrapper, "%s_Roof" % prefix, total_w, floors, room_w)
	if floors > 1:
		_stair_bay(wrapper, body, total_w, FLOOR_H, -1)
		_stair_bay(wrapper, body, total_w, FLOOR_H, 1)
	# Interior camera zone over the rooms + corridor core (the end stair bays sit
	# outside this extent and keep the outdoor profile). One volume per building, so
	# classroom<->corridor transitions never leave it and cannot flicker the profile.
	var zone: CameraInteriorZone = CameraInteriorZone.add_zone(
		wrapper, "InteriorZone",
		Vector3(0.0, float(floors) * FLOOR_H * 0.5, -0.45),
		Vector3(total_w + 0.20, float(floors) * FLOOR_H, 11.30)
	)
	zone.indoor_distance = 4.5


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
	# Gate and south approach: the entrance path between the gate posts stays
	# concrete; the flanking ground beside it is lawn, not apron.
	_box(root, "GateLawn_West", Vector3(19.625, 0.035, -129.5), Vector3(3.25, 0.07, 7.0), GRASS_PLAY_DEEP)
	_box(root, "MainGateWalk", Vector3(25.1, 0.035, -129.5), Vector3(7.7, 0.07, 7.0), CONCRETE)
	_box(root, "GateLawn_East", Vector3(30.475, 0.035, -129.5), Vector3(3.05, 0.07, 7.0), GRASS_PLAY_LIGHT)
	# Central playground: clear open grass between the two columns, in three
	# butt-joined strips of slightly varied natural greens over the same
	# footprint and elevation (x 17.70..32.50, z -157..-133, top y 0.04).
	_box(root, "CentralPlayground_West", Vector3(20.1667, 0.020, -145.0), Vector3(4.9333, 0.04, 24.0), GRASS_PLAY_DEEP)
	_box(root, "CentralPlayground_Centre", Vector3(25.1, 0.020, -145.0), Vector3(4.9333, 0.04, 24.0), GRASS_PLAY)
	_box(root, "CentralPlayground_East", Vector3(30.0333, 0.020, -145.0), Vector3(4.9333, 0.04, 24.0), GRASS_PLAY_LIGHT)
	# Simple playground markings (child-friendly, not cluttered).
	_box(root, "PlayLine_NS", Vector3(25.1, 0.045, -145.0), Vector3(0.20, 0.01, 18.0), WHITE)
	_box(root, "PlayLine_EW", Vector3(25.1, 0.045, -145.0), Vector3(12.0, 0.01, 0.20), WHITE)
	_box(root, "Hopscotch_1", Vector3(22.5, 0.045, -139.0), Vector3(1.2, 0.01, 0.12), WHITE)
	_box(root, "Hopscotch_2", Vector3(22.5, 0.045, -140.5), Vector3(1.2, 0.01, 0.12), WHITE)
	_box(root, "Hopscotch_3", Vector3(22.5, 0.045, -142.0), Vector3(1.2, 0.01, 0.12), WHITE)
	# Perimeter walkways around playground (not occupying center).
	# Perimeter grass bands around the playground (former walk slabs, kept at the
	# same elevation): butt-jointed at the corners — the long E/W bands stop at
	# the S/N bands' inner edges, and the S/N bands span the full corner-to-corner
	# width, so no coplanar overlaps (z-fighting) and no corner gaps. The actual
	# pedestrian routes remain the building corridor floors and the gate path.
	_box(root, "Walk_South", Vector3(25.1, 0.045, -131.5), Vector3(16.0, 0.09, 3.0), GRASS_PLAY)
	_box(root, "Walk_North", Vector3(25.1, 0.045, -158.5), Vector3(16.0, 0.09, 3.0), GRASS_PLAY)
	_box(root, "Walk_West", Vector3(18.4, 0.045, -145.0), Vector3(2.6, 0.09, 24.0), GRASS_PLAY_DEEP)
	_box(root, "Walk_East", Vector3(31.8, 0.045, -145.0), Vector3(2.6, 0.09, 24.0), GRASS_PLAY_LIGHT)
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
	# B shares the east column with A and must face the playground the same way:
	# with yaw -90 its corridor/front (local +Z) points to world -X. At yaw +90 it
	# faced the east boundary and showed its rear wall to the central walkway.
	_building(root, "B", Vector3(38.5, 0.0, -175.0), -PI * 0.5,
		["CLASSROOM 1", "CLASSROOM 2", "CLASSROOM 3", "CLASSROOM 4"],
		["class", "class", "class", "class"], 1, 7.0)


static func _build_amenities(root: Node3D) -> void:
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
	# The Philippine flag stands on the former toilet footprint at the north
	# walkway, replacing the toilet block and wash station entirely.
	_philippine_flag(root, Vector3(25.1, 0.0, -160.5))
	# Waste bins at perimeter
	for z: float in [-136.0, -154.0]:
		_box(root, "WasteBin", Vector3(19.8, 0.35, z + 1.5), Vector3(0.45, 0.70, 0.45), DOOR_GREEN)


## Authentic Philippine national flag on a school flagpole, standing on the
## former toilet footprint. The flag faces +Z (the central playground) so it
## reads clearly from the courtyard and the gameplay camera.
static func _philippine_flag(root: Node3D, base: Vector3) -> void:
	var pole_mat: StandardMaterial3D = _furniture_material(Color(0.82, 0.83, 0.80), 0.35, 0.60)
	var flag_root: Node3D = Node3D.new()
	flag_root.name = "PhilippineFlag"
	flag_root.position = base
	root.add_child(flag_root)
	# Grounded concrete footing and metal pole.
	_fbox(flag_root, "FlagFooting", Vector3(0.0, 0.08, 0.0), Vector3(0.70, 0.16, 0.70), _matte_concrete())
	_tube(flag_root, "Flagpole", Vector3(0.0, 3.10, 0.0), 0.05, 6.0, pole_mat)
	_mesh_instance(flag_root, "FlagFinial", _sphere_mesh(0.075), Vector3(0.0, 6.15, 0.0), pole_mat)
	# Cloth: one subdivided mesh (1.60 x 0.80 m, exactly 2:1) carrying the complete
	# flag design as a generated texture and displaced by the wind shader.
	var cloth: MeshInstance3D = MeshInstance3D.new()
	cloth.name = "FlagCloth"
	cloth.position = Vector3(0.06, 5.90, 0.0)
	cloth.rotation.y = -0.20
	cloth.rotation.z = -0.03
	cloth.mesh = _flag_cloth_mesh(1.60, 0.80, 40, 14)
	var flag_mat: ShaderMaterial = ShaderMaterial.new()
	flag_mat.shader = _flag_shader()
	flag_mat.set_shader_parameter("flag_texture", _flag_texture())
	flag_mat.set_shader_parameter("main_amp", 0.10)
	flag_mat.set_shader_parameter("secondary_amp", 0.03)
	flag_mat.set_shader_parameter("main_freq", 1.5)
	flag_mat.set_shader_parameter("secondary_freq", 2.7)
	cloth.material_override = flag_mat
	flag_root.add_child(cloth)
	# Small, precise collider so Tonyo walks around the pole, not through it.
	var flag_body: StaticBody3D = StaticBody3D.new()
	flag_body.name = "FlagpoleBody"
	flag_root.add_child(flag_body)
	_collider(flag_body, "FlagpoleCollision", Vector3(0.0, 3.10, 0.0), Vector3(0.14, 6.2, 0.14))
	_collider(flag_body, "FlagFootingCollision", Vector3(0.0, 0.08, 0.0), Vector3(0.66, 0.16, 0.66))


static func _sphere_mesh(radius: float) -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return mesh


## Subdivided flag cloth in the XY plane; UV (0,0) is the hoist top, so the
## generated texture maps without mirroring.
static func _flag_cloth_mesh(width: float, height: float, cols: int, rows: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in rows + 1:
		for col: int in cols + 1:
			var u: float = float(col) / float(cols)
			var v: float = float(row) / float(rows)
			st.set_normal(Vector3(0.0, 0.0, 1.0))
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(u * width, -v * height, 0.0))
	for row: int in rows:
		for col: int in cols:
			var i: int = row * (cols + 1) + col
			var i2: int = i + 1
			var i3: int = i + cols + 1
			var i4: int = i3 + 1
			for idx: int in [i, i3, i2, i2, i3, i4]:
				st.add_index(idx)
	return st.commit()


## Wind shader: amplitude grows with the square of the distance from the hoist,
## so UV.x = 0 stays pinned to the pole. Two travelling sines plus vertical flutter.
static func _flag_shader() -> Shader:
	var shader: Shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

uniform sampler2D flag_texture : source_color, filter_linear;
uniform float main_amp = 0.10;
uniform float secondary_amp = 0.03;
uniform float main_freq = 1.5;
uniform float secondary_freq = 2.7;

void vertex() {
	float edge = UV.x;
	float t = TIME * 6.2831853;
	float p1 = edge * 5.0 - t * main_freq;
	float p2 = edge * 9.0 - t * secondary_freq + UV.y * 3.0;
	float envelope = pow(UV.x, 2.0);
	float base = sin(p1) * main_amp + sin(p2) * secondary_amp + sin(t * 0.8 + UV.y * 5.0) * 0.008;
	float slope = cos(p1) * 5.0 * main_amp + cos(p2) * 9.0 * secondary_amp;
	float dzdx = slope * envelope + base * 2.0 * UV.x;
	VERTEX.z += base * envelope;
	VERTEX.y += sin(edge * 8.0 - t * 1.6) * 0.012 * envelope;
	NORMAL = normalize(vec3(-dzdx, 0.0, 1.0));
}

void fragment() {
	ALBEDO = texture(flag_texture, UV).rgb;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
"""
	return shader


## Complete Philippine flag texture: royal blue over scarlet, white hoist
## triangle, golden sun with eight rays and three five-pointed stars.
static func _flag_texture() -> ImageTexture:
	var w: int = 512
	var h: int = 256
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(0, 0, w, h / 2), Color(0.0, 0.22, 0.66))
	img.fill_rect(Rect2i(0, h / 2, w, h / 2), Color(0.81, 0.07, 0.15))
	var apex: float = float(h) * 0.8660254
	var white: Color = Color(0.97, 0.97, 0.94)
	for y: int in h:
		var half: float = absf(float(y) - float(h) * 0.5) / (float(h) * 0.5)
		var x_end: int = int(round(apex * (1.0 - half)))
		if x_end > 0:
			img.fill_rect(Rect2i(0, y, x_end, 1), white)
	var gold: Color = Color(0.99, 0.82, 0.09)
	var sun: Vector2 = Vector2(apex / 3.0, float(h) * 0.5)
	_flag_disc(img, sun, 17.0, gold)
	for i: int in 8:
		_flag_ray(img, sun, float(i) * PI / 4.0, 16.0, 33.0, 3.0, gold)
	_flag_disc(img, sun, 9.0, gold)
	var star_centres: Array[Vector2] = [
		Vector2(18.0, 18.0), Vector2(18.0, float(h) - 18.0), Vector2(apex - 22.0, float(h) * 0.5)]
	for centre: Vector2 in star_centres:
		_flag_star(img, centre, 11.0, 4.5, gold)
	return ImageTexture.create_from_image(img)


static func _flag_disc(img: Image, centre: Vector2, radius: float, color: Color) -> void:
	for y: int in range(int(centre.y - radius), int(centre.y + radius) + 1):
		for x: int in range(int(centre.x - radius), int(centre.x + radius) + 1):
			if Vector2(x, y).distance_to(centre) <= radius:
				_set_flag_pixel(img, x, y, color)


static func _flag_ray(img: Image, centre: Vector2, angle: float, r0: float, r1: float,
		half_w: float, color: Color) -> void:
	var dir: Vector2 = Vector2(cos(angle), sin(angle))
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var steps: int = int((r1 - r0) * 2.0)
	for i: int in steps:
		var t: float = r0 + (r1 - r0) * float(i) / float(steps)
		for w: int in range(-int(half_w), int(half_w) + 1):
			var p: Vector2 = centre + dir * t + perp * float(w)
			_set_flag_pixel(img, int(p.x), int(p.y), color)


static func _flag_star(img: Image, centre: Vector2, outer: float, inner: float, color: Color) -> void:
	var poly: Array[Vector2] = []
	for i: int in 10:
		var r: float = outer if i % 2 == 0 else inner
		var ang: float = -PI * 0.5 + float(i) * PI / 5.0
		poly.append(centre + Vector2(cos(ang), sin(ang)) * r)
	for y: int in range(int(centre.y - outer), int(centre.y + outer) + 1):
		for x: int in range(int(centre.x - outer), int(centre.x + outer) + 1):
			if _point_in_polygon(Vector2(x, y), poly):
				_set_flag_pixel(img, x, y, color)


static func _point_in_polygon(p: Vector2, poly: Array[Vector2]) -> bool:
	var inside: bool = false
	var j: int = poly.size() - 1
	for i: int in poly.size():
		if (poly[i].y > p.y) != (poly[j].y > p.y):
			var xi: float = (poly[j].x - poly[i].x) * (p.y - poly[i].y) / (poly[j].y - poly[i].y) + poly[i].x
			if p.x < xi:
				inside = not inside
		j = i
	return inside


static func _set_flag_pixel(img: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, color)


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
