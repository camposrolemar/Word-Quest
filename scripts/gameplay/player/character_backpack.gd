class_name CharacterBackpack
extends Node3D
## Shared low-poly school backpack worn by both playable characters.
##
## The landing-page illustration shows one blue backpack on the Boy and one pink
## backpack on the Girl. The shapes are the same: a soft rectangular bag, a top flap,
## a front pocket, two side pockets, a carry handle, two buckles and two shoulder
## straps. This node builds that shape once in UpperChest-bone local units and lets
## CharacterProfiles supply the two colourways, so the two avatars cannot drift into
## different backpack designs.
##
## Geometry is authored in the bone's local units. The imported Kenney skeleton carries
## a 45x world scale at the 0.45 avatar scale, so the numbers below read as centimetres
## on the child (0.0084 local width = 0.378 m) rather than metres in the scene.
##
## The bag is a separate scene attached by Player3D through a BoneAttachment3D on the
## UpperChest bone. No shared mesh, skin, skeleton or animation asset is modified.

const BODY_SIZE: Vector3 = Vector3(0.0084, 0.0088, 0.0033)
## The fit probe measured the torso's back surface at z = -0.0024 in UpperChest space
## and its front at +0.0033. The bag front now sits at -0.00265, so it rests on the
## back instead of hanging 9 cm behind it, and the straps follow the measured chest.
const BODY_CENTRE: Vector3 = Vector3(0.0, -0.0024, -0.0043)
const FLAP_SIZE: Vector3 = Vector3(0.0087, 0.0034, 0.0037)
const FLAP_CENTRE: Vector3 = Vector3(0.0, 0.00125, -0.0045)
const POCKET_SIZE: Vector3 = Vector3(0.0066, 0.0042, 0.0010)
const POCKET_CENTRE: Vector3 = Vector3(0.0, -0.0043, -0.00625)
const SIDE_POCKET_SIZE: Vector3 = Vector3(0.0011, 0.0040, 0.0024)
const SIDE_POCKET_X: float = 0.00455
const SIDE_POCKET_Y: float = -0.0040
const SIDE_POCKET_Z: float = -0.0043
const BUCKLE_SIZE: Vector3 = Vector3(0.0011, 0.0010, 0.0006)
const BUCKLE_X: float = 0.0024
const BUCKLE_Y: float = -0.0021
const BUCKLE_Z: float = -0.00682
const HANDLE_BAR_SIZE: Vector3 = Vector3(0.0038, 0.00045, 0.00045)
const HANDLE_POST_SIZE: Vector3 = Vector3(0.00045, 0.0010, 0.00045)
const HANDLE_Y: float = 0.00325
const HANDLE_Z: float = -0.0042
const STRAP_HALF_WIDTH: float = 0.00062
const STRAP_X: float = 0.00265
const STRAP_POINTS: Array[Vector3] = [
	Vector3(0.0, 0.00215, -0.00330),
	Vector3(0.0, 0.00315, -0.00180),
	Vector3(0.0, 0.00355, 0.00030),
	Vector3(0.0, 0.00255, 0.00280),
	Vector3(0.0, 0.00020, 0.00345),
	Vector3(0.0, -0.00260, 0.00335),
	Vector3(0.0, -0.00470, 0.00300),
]

@export var pack_color: Color = Color(0.12, 0.36, 0.72)
@export var accent_color: Color = Color(0.09, 0.26, 0.56)
@export var strap_color: Color = Color(0.10, 0.30, 0.62)
@export var metal_color: Color = Color(0.95, 0.76, 0.28)

var _built: bool = false
var _materials: Dictionary = {}


func _ready() -> void:
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	_add_box("PackBody", BODY_SIZE, BODY_CENTRE, pack_color)
	_add_box("Flap", FLAP_SIZE, FLAP_CENTRE, accent_color)
	_add_box("Pocket", POCKET_SIZE, POCKET_CENTRE, pack_color)
	for side: int in [-1, 1]:
		var suffix: String = "Left" if side < 0 else "Right"
		_add_box(
			"SidePocket%s" % suffix,
			SIDE_POCKET_SIZE,
			Vector3(float(side) * SIDE_POCKET_X, SIDE_POCKET_Y, SIDE_POCKET_Z),
			accent_color
		)
		_add_box(
			"Buckle%s" % suffix,
			BUCKLE_SIZE,
			Vector3(float(side) * BUCKLE_X, BUCKLE_Y, BUCKLE_Z),
			metal_color
		)
		_add_strap(side)
	_add_box("HandleBar", HANDLE_BAR_SIZE, Vector3(0.0, HANDLE_Y, HANDLE_Z), accent_color)
	for side: int in [-1, 1]:
		_add_box(
			"HandlePost%s" % ("Left" if side < 0 else "Right"),
			HANDLE_POST_SIZE,
			Vector3(float(side) * 0.00155, HANDLE_Y - 0.0005, HANDLE_Z),
			accent_color
		)


func _add_box(
	part_name: String, size: Vector3, centre: Vector3, colour: Color
) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = part_name
	instance.mesh = box
	instance.position = centre
	instance.material_override = _material(colour)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


## One shoulder strap as a flat ribbon following a measured curve over the shoulder and
## down the front of the chest. It is deliberately not skinned: the whole strap follows
## UpperChest with the bag, and the body underneath does not deform independently of that
## bone in the idle/run/jump clips.
func _add_strap(side: int) -> void:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var x: float = float(side) * STRAP_X
	for index: int in range(STRAP_POINTS.size() - 1):
		var from: Vector3 = STRAP_POINTS[index]
		var to: Vector3 = STRAP_POINTS[index + 1]
		var tangent: Vector3 = (to - from).normalized()
		var normal: Vector3 = tangent.cross(Vector3.RIGHT)
		if normal.length_squared() < 0.0000001:
			normal = Vector3(0.0, 0.0, 1.0)
		normal = normal.normalized()
		# Keep the ribbon's face pointing away from the torso. The curve crosses the top
		# of the shoulder, so the sign has to be chosen from the local position.
		var outwards: Vector3 = Vector3(x, from.y, from.z)
		if normal.dot(outwards) < 0.0:
			normal = -normal
		var base: int = vertices.size()
		vertices.append(Vector3(x - STRAP_HALF_WIDTH, from.y, from.z))
		vertices.append(Vector3(x + STRAP_HALF_WIDTH, from.y, from.z))
		vertices.append(Vector3(x - STRAP_HALF_WIDTH, to.y, to.z))
		vertices.append(Vector3(x + STRAP_HALF_WIDTH, to.y, to.z))
		for _vertex: int in 4:
			normals.append(normal)
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 3)
		indices.append(base)
		indices.append(base + 3)
		indices.append(base + 2)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Strap%s" % ("Left" if side < 0 else "Right")
	instance.mesh = mesh
	instance.material_override = _material(strap_color, true)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _material(colour: Color, double_sided: bool = false) -> StandardMaterial3D:
	var key: String = "%s|%s" % [colour.to_html(), str(double_sided)]
	var cached: StandardMaterial3D = _materials.get(key) as StandardMaterial3D
	if cached != null:
		return cached
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.93
	material.metallic = 0.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if double_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material
