class_name CharacterSombrero
extends Node3D
## Shared low-poly straw sombrero (wide sun hat) worn by both playable characters.
##
## The landing-page illustration gives the Girl a straw sun hat with a broad brim, a
## low rounded crown and a pink ribbon band. The task asks the same sombrero on both
## characters, so the Boy wears it too: it is the project's shared hat accessory and
## the only hat reference available. The brim, crown, crown dome, ribbon band and
## brim shading are all authored in Head-bone local units, which is where Player3D
## attaches this scene through a BoneAttachment3D. No shared rig, skin or animation
## asset is modified.
##
## The brim is a single ArrayMesh so its woven straw colouring can vary per vertex
## without a texture. Everything else is a primitive mesh with a solid material.

## The brim sits 0.0092 head-bone units above the Head joint. With the 45x rig scale
## that is 0.414 m, i.e. just above the eyebrows and below the 0.502 m hair crown, so
## the hat is worn on the head instead of perching above it. The 0.0090 outer radius is
## 1.82 head-widths across, matching the landing-page sun hat.
const BRIM_Y: float = 0.0092
const BRIM_SEGMENTS: int = 28
const BRIM_INNER_RADIUS: float = 0.0038
const BRIM_OUTER_RADIUS: float = 0.0090
const BRIM_THICKNESS: float = 0.00030
## A low, crown-hugging crown rather than the first pass's 0.00635 x 0.0066 bucket:
## 0.19 m wide and 0.16 m tall on the child, so the wide brim reads as a sombrero.
const CROWN_BOTTOM_RADIUS: float = 0.0044
const CROWN_TOP_RADIUS: float = 0.0039
const CROWN_HEIGHT: float = 0.0030
const CROWN_Y: float = BRIM_Y + CROWN_HEIGHT * 0.5
const CROWN_DOME_RADIUS: float = CROWN_TOP_RADIUS
const CROWN_DOME_HEIGHT: float = 0.0022
## Centre the squashed dome on the open cylinder top. The first pass lifted it by
## 40% of its height, which left a visible ring gap between the crown wall and the dome.
const CROWN_DOME_Y: float = BRIM_Y + CROWN_HEIGHT
const BAND_RADIUS: float = 0.00446
const BAND_Y: float = BRIM_Y + 0.00050
const BAND_HEIGHT: float = 0.00090
const BAND_EDGE_HEIGHT: float = 0.00022
const BAND_EDGE_Y: float = BRIM_Y + 0.00010

@export var straw_color: Color = Color(0.90, 0.74, 0.46)
@export var straw_dark_color: Color = Color(0.74, 0.56, 0.30)
## Landing-page band (#F2708A over #C24E74), not the first pass's hot magenta.
@export var band_color: Color = Color(0.949, 0.439, 0.541)
@export var band_dark_color: Color = Color(0.761, 0.306, 0.455)

var _built: bool = false


func _ready() -> void:
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	_add_brim()
	_add_crown()
	_add_crown_dome()
	_add_band()
	_add_band_edge()


func _add_brim() -> void:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	for segment: int in BRIM_SEGMENTS:
		var angle: float = TAU * float(segment) / float(BRIM_SEGMENTS)
		var next_angle: float = TAU * float(segment + 1) / float(BRIM_SEGMENTS)
		# The outer edge droops slightly all round, with a little extra dip front and
		# back. That reads as a woven straw brim rather than a flat disc.
		var lift: float = (
			-0.00055
			+ 0.00028 * absf(sin(angle * 2.0))
			- 0.00018 * maxf(cos(angle), 0.0)
		)
		var next_lift: float = (
			-0.00055
			+ 0.00028 * absf(sin(next_angle * 2.0))
			- 0.00018 * maxf(cos(next_angle), 0.0)
		)
		var outer_radius: float = BRIM_OUTER_RADIUS + 0.00025 * cos(3.0 * angle)
		var next_outer_radius: float = BRIM_OUTER_RADIUS + 0.00025 * cos(3.0 * next_angle)
		var top_lifted: float = lift
		var next_top_lifted: float = next_lift
		var shade: float = 0.90 + 0.10 * (0.5 + 0.5 * cos(float(segment) * 2.0))
		var outer_shade: float = 0.72 + 0.08 * (0.5 + 0.5 * cos(float(segment) * 2.0))
		var top_light: Color = straw_color.lerp(straw_dark_color, clampf(shade, 0.0, 1.0))
		var top_outer: Color = straw_dark_color.lerp(straw_color, clampf(outer_shade, 0.0, 1.0))
		var bottom_colour: Color = straw_dark_color.darkened(0.12)

		var a: Vector3 = Vector3(
			BRIM_INNER_RADIUS * sin(angle),
			BRIM_Y,
			BRIM_INNER_RADIUS * cos(angle)
		)
		var b: Vector3 = Vector3(
			outer_radius * sin(angle),
			BRIM_Y + top_lifted,
			outer_radius * cos(angle)
		)
		var c: Vector3 = Vector3(
			next_outer_radius * sin(next_angle),
			BRIM_Y + next_top_lifted,
			next_outer_radius * cos(next_angle)
		)
		var d: Vector3 = Vector3(
			BRIM_INNER_RADIUS * sin(next_angle),
			BRIM_Y,
			BRIM_INNER_RADIUS * cos(next_angle)
		)
		var a_bottom: Vector3 = a + Vector3(0.0, -BRIM_THICKNESS, 0.0)
		var b_bottom: Vector3 = b + Vector3(0.0, -BRIM_THICKNESS, 0.0)
		var c_bottom: Vector3 = c + Vector3(0.0, -BRIM_THICKNESS, 0.0)
		var d_bottom: Vector3 = d + Vector3(0.0, -BRIM_THICKNESS, 0.0)

		var base: int = vertices.size()
		# Top surface.
		vertices.append(a); normals.append(Vector3.UP); colours.append(top_light)
		vertices.append(b); normals.append(Vector3.UP); colours.append(top_outer)
		vertices.append(c); normals.append(Vector3.UP); colours.append(top_outer)
		vertices.append(d); normals.append(Vector3.UP); colours.append(top_light)
		indices.append(base + 0); indices.append(base + 1); indices.append(base + 2)
		indices.append(base + 0); indices.append(base + 2); indices.append(base + 3)
		# Bottom surface.
		base = vertices.size()
		vertices.append(b_bottom); normals.append(Vector3.DOWN); colours.append(bottom_colour)
		vertices.append(a_bottom); normals.append(Vector3.DOWN); colours.append(bottom_colour)
		vertices.append(d_bottom); normals.append(Vector3.DOWN); colours.append(bottom_colour)
		vertices.append(c_bottom); normals.append(Vector3.DOWN); colours.append(bottom_colour)
		indices.append(base + 0); indices.append(base + 1); indices.append(base + 2)
		indices.append(base + 0); indices.append(base + 2); indices.append(base + 3)
		# Outer rim.
		base = vertices.size()
		vertices.append(b); normals.append(Vector3(sin(angle), 0.0, cos(angle))); colours.append(straw_dark_color)
		vertices.append(b_bottom); normals.append(Vector3(sin(angle), 0.0, cos(angle))); colours.append(straw_dark_color)
		vertices.append(c_bottom); normals.append(Vector3(sin(next_angle), 0.0, cos(next_angle))); colours.append(straw_dark_color)
		vertices.append(c); normals.append(Vector3(sin(next_angle), 0.0, cos(next_angle))); colours.append(straw_dark_color)
		indices.append(base + 0); indices.append(base + 1); indices.append(base + 2)
		indices.append(base + 0); indices.append(base + 2); indices.append(base + 3)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Brim"
	instance.mesh = mesh
	instance.material_override = _vertex_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _add_crown() -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = CROWN_TOP_RADIUS
	cylinder.bottom_radius = CROWN_BOTTOM_RADIUS
	cylinder.height = CROWN_HEIGHT
	cylinder.radial_segments = 20
	cylinder.rings = 1
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Crown"
	instance.mesh = cylinder
	instance.position = Vector3(0.0, CROWN_Y, 0.0)
	instance.material_override = _solid_material(straw_color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _add_crown_dome() -> void:
	var dome: SphereMesh = SphereMesh.new()
	dome.radius = CROWN_DOME_RADIUS
	dome.height = CROWN_DOME_HEIGHT
	dome.radial_segments = 20
	dome.rings = 5
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "CrownDome"
	instance.mesh = dome
	instance.position = Vector3(0.0, CROWN_DOME_Y, 0.0)
	instance.material_override = _solid_material(straw_color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _add_band() -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = BAND_RADIUS
	cylinder.bottom_radius = BAND_RADIUS
	cylinder.height = BAND_HEIGHT
	cylinder.radial_segments = 24
	cylinder.rings = 1
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Band"
	instance.mesh = cylinder
	instance.position = Vector3(0.0, BAND_Y, 0.0)
	instance.material_override = _solid_material(band_color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _add_band_edge() -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = BAND_RADIUS + 0.00008
	cylinder.bottom_radius = BAND_RADIUS + 0.00008
	cylinder.height = BAND_EDGE_HEIGHT
	cylinder.radial_segments = 24
	cylinder.rings = 1
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "BandEdge"
	instance.mesh = cylinder
	instance.position = Vector3(0.0, BAND_EDGE_Y, 0.0)
	instance.material_override = _solid_material(band_dark_color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _vertex_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	material.metallic = 0.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _solid_material(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.93
	material.metallic = 0.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return material
