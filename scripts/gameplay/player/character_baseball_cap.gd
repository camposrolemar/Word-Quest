class_name CharacterBaseballCap
extends Node3D
## Baseball cap built from the CC0 "Hat set: fedora, top hat and cap" GLB
## (Innerscene, CC0-1.0). The GLB's cap crown + curved visor + button meshes
## are extracted, centred, scaled to the Boy's head, and recoloured:
## blue crown/visor, red side/back panels (via per-vertex colour on the crown),
## cream button, yellow mountain emblem on the front.

## Colours applied by Player3D (cap_crown_color etc.); declared here so those
## set() calls actually configure this cap instead of silently no-oping.
@export var crown_color: Color = Color(0.22, 0.42, 0.76)
@export var panel_color: Color = Color(0.78, 0.18, 0.18)
@export var brim_color: Color = Color(0.18, 0.36, 0.70)
@export var emblem_color: Color = Color(0.95, 0.78, 0.15)

const GLB_SCENE: PackedScene = preload("res://assets/models/hats/hat_set.glb")

var _built: bool = false
static var _mesh_cache: Dictionary = {}


func _ready() -> void:
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	var cache_key: String = "%s|%s|%s|%s" % [crown_color, panel_color, brim_color, emblem_color]
	var meshes: Dictionary = _mesh_cache.get(cache_key, {}) as Dictionary
	if meshes.is_empty():
		meshes = _build_meshes()
		if meshes.is_empty():
			return
		_mesh_cache[cache_key] = meshes
	_add_part("Crown", meshes.get("crown") as Mesh, _vertex_material())
	_add_part("Brim", meshes.get("visor") as Mesh, _solid_material(brim_color))
	_add_part("Button", meshes.get("button") as Mesh, _solid_material(Color(0.95, 0.92, 0.85)))
	_add_part("Emblem", meshes.get("emblem") as Mesh, _solid_material(emblem_color))


func _add_part(part_name: String, mesh: Mesh, material: Material) -> void:
	if mesh == null:
		return
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = part_name
	inst.mesh = mesh
	inst.material_override = material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _build_meshes() -> Dictionary:
	print("[WQ-START] CharacterBaseballCap: building cap meshes (first build)")
	# Do NOT add the instance to the tree — keep the GLB off-tree so its extra
	# meshes (fedora, top hat, panel seams) never render as stray specks.
	var inst: Node = GLB_SCENE.instantiate()

	var crown_mi: MeshInstance3D = _find(inst, "Cloth cap open crown")
	var visor_mi: MeshInstance3D = _find(inst, "Cap curved attached visor")
	var button_mi: MeshInstance3D = _find(inst, "Cap crown button")
	if crown_mi == null or crown_mi.mesh == null:
		push_error("CharacterBaseballCap: crown mesh missing in hat_set.glb "
			+ "(expected 'Cloth cap open crown' / 'Cap curved attached visor' / 'Cap crown button')")
		return {}

	# common center + scale based on the crown mesh
	var crown_arrays: Array = crown_mi.mesh.surface_get_arrays(0)
	var crown_verts: PackedVector3Array = crown_arrays[Mesh.ARRAY_VERTEX]
	var cmin := Vector3(1e9, 1e9, 1e9)
	var cmax := Vector3(-1e9, -1e9, -1e9)
	for v in crown_verts:
		var wv: Vector3 = crown_mi.transform * v
		cmin = Vector3(minf(cmin.x, wv.x), minf(cmin.y, wv.y), minf(cmin.z, wv.z))
		cmax = Vector3(maxf(cmax.x, wv.x), maxf(cmax.y, wv.y), maxf(cmax.z, wv.z))
	var common_center: Vector3 = (cmin + cmax) * 0.5
	var common_scale: float = 0.0044 / ((cmax.x - cmin.x) * 0.5)
	# Y offset: place the cap's center (sweatband) at 0.009 bone units (head center)
	# The crown's local center Y maps to the cap center; shift so sweatband (bottom)
	# sits at ~0.008.
	var sweatband_local_y: float = cmin.y - common_center.y  # negative
	var y_offset: float = 0.008 - sweatband_local_y * common_scale

	var meshes: Dictionary = {}
	meshes["crown"] = _convert(crown_mi, true, common_center, common_scale, y_offset)
	if visor_mi != null and visor_mi.mesh != null:
		meshes["visor"] = _convert(visor_mi, false, common_center, common_scale, y_offset)
	if button_mi != null and button_mi.mesh != null:
		meshes["button"] = _convert(button_mi, false, common_center, common_scale, y_offset)
	meshes["emblem"] = _make_emblem().mesh
	print("[WQ-START] CharacterBaseballCap: cap meshes ready")
	return meshes


func _find(root: Node, mesh_name: String) -> MeshInstance3D:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != null and mi.name == mesh_name:
			return mi
	return null


func _convert(mi: MeshInstance3D, colorize: bool, common_center: Vector3, common_scale: float, y_offset: float) -> ArrayMesh:
	var src: Mesh = mi.mesh
	var arrays: Array = src.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var mi_transform: Transform3D = mi.transform

	var new_verts: PackedVector3Array = PackedVector3Array()
	var new_norms: PackedVector3Array = PackedVector3Array()
	var new_cols: PackedColorArray = PackedColorArray()
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	for i in verts.size():
		# transform vertex by the mesh instance's transform (GLB space)
		var world_v: Vector3 = mi_transform * verts[i]
		var v: Vector3 = (world_v - common_center) * common_scale
		v.y += y_offset
		new_verts.append(v)
		if norms.size() > i:
			new_norms.append(norms[i])
		if colorize:
			var frontness: float = world_v.z - common_center.z
			var t: float = 0.0
			if frontness > 0.01:
				t = 1.0
			elif frontness > -0.01:
				t = (frontness + 0.01) / 0.02
			new_cols.append(panel_color.lerp(crown_color, t))
		else:
			new_cols.append(Color.WHITE)

	var new_arrays: Array = []
	new_arrays.resize(Mesh.ARRAY_MAX)
	new_arrays[Mesh.ARRAY_VERTEX] = new_verts
	if new_norms.size() > 0:
		new_arrays[Mesh.ARRAY_NORMAL] = new_norms
	if colorize:
		new_arrays[Mesh.ARRAY_COLOR] = new_cols
	new_arrays[Mesh.ARRAY_INDEX] = idx

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
	return mesh


func _vertex_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	material.metallic = 0.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _solid_material(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.85
	material.metallic = 0.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return material


func _make_emblem() -> MeshInstance3D:
	var stl: SurfaceTool = SurfaceTool.new()
	stl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w: float = 0.0016
	var base_y: float = 0.0098
	var peak_y: float = 0.0110
	var z: float = 0.0046
	stl.set_normal(Vector3(0.0, 0.0, 1.0))
	stl.add_vertex(Vector3(-half_w, base_y, z))
	stl.add_vertex(Vector3(0.0, peak_y, z))
	stl.add_vertex(Vector3(half_w, base_y, z))
	stl.set_normal(Vector3(0.0, 0.0, -1.0))
	stl.add_vertex(Vector3(half_w, base_y, z - 0.0002))
	stl.add_vertex(Vector3(0.0, peak_y, z - 0.0002))
	stl.add_vertex(Vector3(-half_w, base_y, z - 0.0002))
	var mesh: ArrayMesh = stl.commit()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Emblem"
	instance.mesh = mesh
	instance.material_override = _solid_material(emblem_color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance