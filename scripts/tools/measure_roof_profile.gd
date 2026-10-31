extends SceneTree
## Measures a roof piece's underside profile, in the piece's own local space, so a gable infill
## triangle and a roof height are derived from the real surface rather than scaled by eye off a
## different roof.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/measure_roof_profile.gd
##
## Same technique as the prototype's `measure_models.gd` underside probe. That file is a frozen
## prototype artefact and is deliberately left untouched, so this lives beside the production
## scripts instead. Every number comes from `ModelLibrary`, so a re-import moves the result rather
## than invalidating it.
##
## WHY SEVERAL Z PLANES. A first version of this tool fired only along the gable wall plane and
## produced a non-monotonic result -- y falling to 0.446 at |x| = 2.625 and then *rising* to 0.859
## at |x| = 2.875. That is not a roof surface, it is the gable end's own verge/rake boards being
## hit instead of the tile shell. A gable roof's tile shell is prismatic along the ridge, so the
## true cross-section is what the MID-RIDGE plane reports; the gable plane reports the rake trim
## bolted onto the end of it. Both are printed side by side so the two can be told apart.

## `building_half_depth` is half the building's depth along the ridge, i.e. where its gable wall
## plane falls inside the piece once the piece is positioned by its bounds centre.
const PROBES: Array[Dictionary] = [
	{
		"key": "roof_tiles_4x4",
		"note": "CONTROL: 4 x 4 m footprint, the cottage's roof",
		"building_half_depth": 2.0,
		"z_planes": [0.0, 2.041],
		"from_y": -0.55,
		"step": 0.25,
	},
	{
		"key": "roof_6x8",
		"note": "6 m x 8 m footprint; ridge along local Z, so slopes fall toward +/-X",
		"building_half_depth": 4.0,
		"z_planes": [0.0, 2.0, 3.9874],
		"from_y": -0.80,
		"step": 0.25,
	},
]


func _initialize() -> void:
	for entry: Dictionary in PROBES:
		_report(entry)
	quit(0)


func _report(entry: Dictionary) -> void:
	var key: String = str(entry.get("key", ""))
	var packed: PackedScene = ModelLibrary.village(key)
	if packed == null:
		print("%s  LOAD FAILED" % key)
		return
	var box: AABB = ModelLibrary.bounds_of(packed)
	var centre: Vector3 = box.get_center()
	print("")
	print("=== %s ===" % key)
	print("  %s" % entry.get("note", ""))
	print("  bounds size=(%.3f, %.3f, %.3f)  min=(%.3f, %.3f, %.3f)  max=(%.3f, %.3f, %.3f)" % [
		box.size.x, box.size.y, box.size.z,
		box.position.x, box.position.y, box.position.z,
		box.end.x, box.end.y, box.end.z,
	])
	print("  bounds centre=(%.3f, %.3f, %.3f)" % [centre.x, centre.y, centre.z])
	print("  -> when placed by its bounds centre, the piece's ORIGIN lands %.3f below the centre" % (-centre.y))
	print("  building half-depth %.3f -> gable wall plane at local z = %.4f" % [
		float(entry.get("building_half_depth", 2.0)),
		float(entry.get("building_half_depth", 2.0)) - centre.z,
	])

	var root: Node = packed.instantiate()
	var triangles: PackedVector3Array = _triangles_of(root)
	root.free()
	if triangles.is_empty():
		print("  no triangles")
		return

	var from_y: float = float(entry.get("from_y", 0.40))
	var step: float = float(entry.get("step", 0.25))
	var z_planes: Array = entry.get("z_planes", [0.0])

	var header: String = "    %8s" % "x"
	for z_value: float in z_planes:
		header += "  %12s" % ("y@z=%.2f" % z_value)
	print("")
	print("  LOWEST geometry above local y=%.2f, rays fired straight up:" % from_y)
	print(header)
	var x: float = box.position.x
	while x <= box.end.x + 0.0001:
		var row: String = "    %+8.3f" % x
		for z_value: float in z_planes:
			var lowest: float = INF
			for index: int in range(0, triangles.size(), 3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(
					Vector3(x, from_y, z_value), Vector3(0.0, 1.0, 0.0),
					triangles[index], triangles[index + 1], triangles[index + 2]
				)
				if hit != null:
					lowest = minf(lowest, (hit as Vector3).y)
			row += "  %12s" % ("none" if lowest == INF else "%+.4f" % lowest)
		print(row)
		x += step

	# The shell's TOP surface, which is what anything standing on the roof has to clear. A roof's
	# underside and its exterior silhouette are different curves whenever the tiles sit on rafters.
	print("")
	print("  HIGHEST geometry, rays fired straight down at local z = 0.00:")
	print("    %8s  %12s" % ["x", "top y"])
	x = box.position.x
	while x <= box.end.x + 0.0001:
		var highest: float = -INF
		for index: int in range(0, triangles.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(
				Vector3(x, box.end.y + 2.0, 0.0), Vector3(0.0, -1.0, 0.0),
				triangles[index], triangles[index + 1], triangles[index + 2]
			)
			if hit != null:
				highest = maxf(highest, (hit as Vector3).y)
		print("    %+8.3f  %12s" % [x, "none" if highest == -INF else "%+.4f" % highest])
		x += step


## Every triangle of a packed scene, in scene-root space. A panel and a panel with a hole in it can
## share an AABB, so the AABB cannot answer "where is the underside".
func _triangles_of(root: Node) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for node: Node in ModelLibrary.collect_nodes_of_class(root, "MeshInstance3D"):
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mesh_instance.mesh
		if mesh == null:
			continue
		var to_root: Transform3D = ModelLibrary.transform_to(root, mesh_instance)
		for surface: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(surface)
			if arrays.is_empty():
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for vertex_index: int in range(0, vertices.size() - 2, 3):
					out.append(to_root * vertices[vertex_index])
					out.append(to_root * vertices[vertex_index + 1])
					out.append(to_root * vertices[vertex_index + 2])
				continue
			for index: int in range(0, indices.size() - 2, 3):
				out.append(to_root * vertices[indices[index]])
				out.append(to_root * vertices[indices[index + 1]])
				out.append(to_root * vertices[indices[index + 2]])
	return out
