extends SceneTree
## Measures the silhouette of the kit's two plaster overhang pieces.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/measure_gable_pieces.gd
##
## WHY. `ModelLibrary.VILLAGE` registers `overhang_long` and `overhang_short` (Overhang_Plaster_Long
## / Overhang_Plaster_Short) but nothing in the production world has ever placed one, and the gable
## ends of every building are filled by a triangle built in-engine instead. If these pieces are the
## kit's own answer to "what fills the triangle under a roof", then a building whose roof profile
## has a kink in it -- which `roof_6x8` does -- can use the kit's own geometry instead of a
## hand-triangulated polygon.
##
## Two probes per x sample, because a gable piece is a flat panel: firing DOWN from above reports
## the top edge of the silhouette and firing UP from below reports the bottom edge. Reading only
## one of them cannot distinguish a triangle from a trapezoid from a plain rectangular panel.

const KEYS: Array[String] = ["overhang_long", "overhang_short"]


func _initialize() -> void:
	for key: String in KEYS:
		_report(key)
	quit(0)


func _report(key: String) -> void:
	var packed: PackedScene = ModelLibrary.village(key)
	if packed == null:
		print("%s  LOAD FAILED" % key)
		return
	var box: AABB = ModelLibrary.bounds_of(packed)
	print("")
	print("=== %s ===" % key)
	print("  bounds  size=(%.3f, %.3f, %.3f)  min=(%.3f, %.3f, %.3f)  max=(%.3f, %.3f, %.3f)" % [
		box.size.x, box.size.y, box.size.z,
		box.position.x, box.position.y, box.position.z,
		box.end.x, box.end.y, box.end.z,
	])
	print("  bounds centre=(%.3f, %.3f, %.3f)" % [
		box.get_center().x, box.get_center().y, box.get_center().z,
	])

	var root: Node = packed.instantiate()
	var triangles: PackedVector3Array = _triangles_of(root)
	root.free()
	if triangles.is_empty():
		print("  no triangles")
		return

	# Cross-sections at several z, so a piece that only slopes in one direction is distinguishable
	# from one that is extruded along z.
	# The ray probes above only report surfaces the ray happens to pass through, which cannot tell
	# a triangle from a jettied cornice. The raw silhouette is in the vertices, so dump them.
	_dump_vertices(triangles, box)

	var z_planes: Array[float] = [box.position.z + 0.01, box.get_center().z, box.end.z - 0.01]
	var header: String = "    %9s" % "x"
	for z_value: float in z_planes:
		header += "  %9s %9s" % ["top@%.2f" % z_value, "bot@%.2f" % z_value]
	print("")
	print(header)
	var x: float = box.position.x
	while x <= box.end.x + 0.0001:
		var row: String = "    %+9.3f" % x
		for z_value: float in z_planes:
			var highest: float = -INF
			var lowest: float = INF
			for index: int in range(0, triangles.size(), 3):
				var down: Variant = null
				if absf(_normal_y(triangles[index], triangles[index + 1], triangles[index + 2])) > 0.0001:
					down = Geometry3D.ray_intersects_triangle(
						Vector3(x, box.end.y + 1.0, z_value), Vector3(0.0, -1.0, 0.0),
						triangles[index], triangles[index + 1], triangles[index + 2]
					)
				if down != null:
					highest = maxf(highest, (down as Vector3).y)
				var up: Variant = Geometry3D.ray_intersects_triangle(
					Vector3(x, box.position.y - 1.0, z_value), Vector3(0.0, 1.0, 0.0),
					triangles[index], triangles[index + 1], triangles[index + 2]
				)
				if up != null:
					lowest = minf(lowest, (up as Vector3).y)
			row += "  %9s %9s" % [
				"none" if highest == -INF else "%+.4f" % highest,
				"none" if lowest == INF else "%+.4f" % lowest,
			]
		print(row)
		x += 0.25


func _normal_y(a: Vector3, b: Vector3, c: Vector3) -> float:
	return (b - a).cross(c - a).normalized().y


## The distinct vertices, rounded and sorted, which is the piece's actual silhouette regardless of
## how its triangles happen to be wound.
func _dump_vertices(triangles: PackedVector3Array, box: AABB) -> void:
	var seen: Dictionary = {}
	for point: Vector3 in triangles:
		var key: Vector3i = Vector3i(
			roundi(point.x * 100.0), roundi(point.y * 100.0), roundi(point.z * 100.0)
		)
		seen[key] = true
	var points: Array[Vector3] = []
	for key: Vector3i in seen.keys():
		points.append(Vector3(float(key.x) * 0.01, float(key.y) * 0.01, float(key.z) * 0.01))
	points.sort()
	print("  %d distinct vertices (x, y, z):" % points.size())
	for point: Vector3 in points:
		print("    %+7.2f %+7.2f %+7.2f" % [point.x, point.y, point.z])


## Every triangle of a packed scene, in scene-root space.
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
