extends SceneTree
## Measuring tool for the Stage 3 distant treeline.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/measure_treeline.gd
##
## The treeline is built from an *existing* nature asset, so before any placement decision can be
## made the asset has to be measured rather than read off a filename: how the imported .gltf is
## structured, which node carries the mesh, how tall it actually is, how many surfaces it draws,
## what those surfaces cost, and whether its materials are alpha-tested (which decides whether a
## MultiMesh batch of them is safe on the GL Compatibility renderer).
##
## Same pattern as `scripts/gameplay/prototype/measure_models.gd`: a throwaway measuring pass that
## prints real numbers, kept in the repository as the evidence behind the `TREELINE_*` constants.

const KEYS: Array[String] = ["tree_common_1", "tree_common_3", "tree_pine_1", "tree_twisted_1"]


func _initialize() -> void:
	for key: String in KEYS:
		_measure(key)
	quit()


func _measure(key: String) -> void:
	print("")
	print("=== %s ===" % key)
	var packed: PackedScene = ModelLibrary.nature(key)
	if packed == null:
		print("  MISSING")
		return
	var instance: Node = packed.instantiate()
	if instance == null:
		print("  cannot instantiate")
		return
	_dump(instance, "")
	var meshes: Array[Node] = ModelLibrary.collect_nodes_of_class(instance, "MeshInstance3D")
	if meshes.is_empty():
		print("  NO MESH INSTANCE")
		instance.free()
		return
	var total_triangles: int = 0
	var union: AABB = AABB()
	var first: bool = true
	for node: Node in meshes:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var box: AABB = mesh_instance.transform * mesh_instance.get_aabb()
		if first:
			union = box
			first = false
		else:
			union = union.merge(box)
		print("  mesh node '%s' local transform %s" % [
			String(mesh_instance.name), str(mesh_instance.transform),
		])
		print("    aabb %s  size (%.3f, %.3f, %.3f)  min y %.3f  max y %.3f" % [
			str(box), box.size.x, box.size.y, box.size.z, box.position.y, box.end.y,
		])
		for surface: int in mesh_instance.mesh.get_surface_count():
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface)
			var triangles: int = 0
			if arrays.size() > 0 and arrays[Mesh.ARRAY_INDEX] != null:
				triangles = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			total_triangles += triangles
			var material: Material = mesh_instance.mesh.surface_get_material(surface)
			var standard: StandardMaterial3D = material as StandardMaterial3D
			print("    surface %d: %d triangles, %d vertices, material '%s' (%s)" % [
				surface, triangles,
				arrays[Mesh.ARRAY_VERTEX].size() if arrays.size() > 0 else 0,
				material.resource_name if material != null else "<none>",
				material.get_class() if material != null else "<none>",
			])
			if standard == null:
				continue
			var texture: Texture2D = standard.albedo_texture
			print("      transparency %d  alpha scissor %.2f  cull %d  vertex colour %s" % [
				standard.transparency, standard.alpha_scissor_threshold,
				standard.cull_mode, str(standard.vertex_color_use_as_albedo),
			])
			print("      albedo %s  texture %s  path '%s'" % [
				str(standard.albedo_color),
				str(texture.get_size()) if texture != null else "<none>",
				texture.resource_path if texture != null else "",
			])
	print("  TOTAL: %d mesh instance(s), %d triangles, height %.3f m (min y %.3f, max y %.3f)" % [
		meshes.size(), total_triangles, union.size.y, union.position.y, union.end.y,
	])
	instance.free()


func _dump(node: Node, indent: String) -> void:
	print("%s%s (%s)" % [indent, String(node.name), node.get_class()])
	for child: Node in node.get_children():
		_dump(child, indent + "  ")
