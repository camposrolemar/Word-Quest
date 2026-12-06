extends Node3D
## READ-ONLY mesh audit of the shipped Girl skirt.
##
## Prints the numbers behind the "uneven / not smoothly connected" look:
##   1. per-column angular spacing and arc length per ring (is the pleat sampled evenly?),
##   2. per-band radius slope around the ring (are there abrupt radial transitions?),
##   3. dihedral angle between neighbouring facets, around the ring and up the skirt,
##   4. per-quad non-planarity (twist) and the angle between the quad's two real triangles,
##   5. normal consistency against the outward radial direction.
##
## Nothing is modified; the mesh is read from the live production GirlSkirt instance.

const OUT: String = "C:/Maglambing-Word-Quest-review/build/skirt_mesh_audit.txt"
const BONE_SCALE: float = 45.0
const PLEATS: int = 10
const COLUMNS: int = 80

var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	await get_tree().process_frame
	var girl: Player3D = Player3D.new()
	girl.name = "Girl"
	girl.control_enabled = false
	girl.face_movement = false
	girl.simulate_physics = false
	girl.analyze_gait = false
	VillageWorld.configure_avatar(girl, "girl")
	add_child(girl)
	for frame: int in 20:
		await get_tree().process_frame
	var skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	if skirt == null or skirt.get_child_count() == 0:
		_log("FAIL: no production skirt")
		_finish()
		return
	var instance: MeshInstance3D = skirt.get_child(0) as MeshInstance3D
	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	_log("verts %d normals %d tris %d" % [vertices.size(), normals.size(), indices.size() / 3])
	_audit(vertices, normals, indices)
	_finish()


func _finish() -> void:
	var file: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_lines))
		file.close()
	for line: String in _lines:
		print(line)
	print("mesh audit written to %s" % OUT)
	get_tree().quit(0)


func _log(text: String) -> void:
	_lines.append(text)


func _audit(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> void:
	# Facets are emitted as 4 vertices / 2 triangles per quad, in order.
	var quads: int = vertices.size() / 4
	# Group facets into rows by their centroid height, and columns by their centroid angle,
	# using the fact that each quad's 4 corners carry the same ring pair.
	var rows: Dictionary = {}
	for quad: int in quads:
		var centroid: Vector3 = (vertices[quad * 4] + vertices[quad * 4 + 1] + vertices[quad * 4 + 2] + vertices[quad * 4 + 3]) * 0.25
		var key: int = int(round(centroid.y * BONE_SCALE * 1000.0))
		if not rows.has(key):
			rows[key] = []
		(rows[key] as Array).append(quad)
	var heights: Array = rows.keys()
	heights.sort()
	_log("")
	_log("== rows (quad bands), top to bottom ==")
	for key: int in heights:
		var height: float = float(key) / 1000.0
		var list: Array = rows[key]
		_log("  band h=%+.4f m  quirks=%d" % [height, list.size()])

	# --- column sampling of one pleat, at the hip band and the hem band ----------
	for band_height: float in [-0.095, -0.135]:
		_log("")
		_log("== pleat sampling at h=%+.3f m (one pleat = 36 deg) ==" % band_height)
		var samples: Array = []
		for quad: int in quads:
			var centre: Vector3 = (vertices[quad * 4] + vertices[quad * 4 + 1] + vertices[quad * 4 + 2] + vertices[quad * 4 + 3]) * 0.25
			if absf(centre.y * BONE_SCALE - band_height) > 0.008:
				continue
			var angle: float = atan2(centre.x, centre.z)
			samples.append({"a": angle, "r": _radius(centre) * BONE_SCALE, "n": normals[quad * 4], "q": quad})
		samples.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["a"]) < float(b["a"]))
		var previous: Dictionary = {}
		for entry: Dictionary in samples:
			if int(entry["a"] * 1000.0) < 0:
				continue
			if float(entry["a"]) > TAU / float(PLEATS) + 0.002:
				break
			var delta: float = 0.0
			if not previous.is_empty():
				delta = rad_to_deg(float(entry["a"]) - float(previous["a"]))
			_log("  ang %+6.2f deg  radius %.4f m  arc %.1f mm  delta %5.2f deg  %s" % [
				rad_to_deg(float(entry["a"])), float(entry["r"]),
				absf(delta) * PI / 180.0 * float(entry["r"]) * 1000.0, delta,
				_normal_tag(entry["n"]),
			])
			previous = entry

	# --- dihedral angles between angular neighbours, per band --------------------
	_log("")
	_log("== dihedral angle between angular neighbours (deg), per band ==")
	for key: int in heights:
		var height: float = float(key) / 1000.0
		var list: Array = rows[key]
		var sorted: Array = list.duplicate()
		sorted.sort_custom(func(a: int, b: int) -> bool:
			return atan2(_centre(vertices, a).x, _centre(vertices, a).z) < atan2(_centre(vertices, b).x, _centre(vertices, b).z))
		var angles: Dictionary = {}
		for quad: int in sorted:
			var centre: Vector3 = _centre(vertices, quad)
			angles[int(round(wrapf(atan2(centre.x, centre.z), 0.0, TAU) * 100.0))] = quad
		var ordered: Array = angles.keys()
		ordered.sort()
		var deltas: PackedStringArray = PackedStringArray()
		for index: int in ordered.size():
			var current: int = int(angles[ordered[index]])
			var following: int = int(angles[ordered[(index + 1) % ordered.size()]])
			var a: Vector3 = normals[current * 4]
			var b: Vector3 = normals[following * 4]
			deltas.append("%.0f" % rad_to_deg(a.angle_to(b)))
		_log("  h=%+.3f: %s" % [height, ", ".join(deltas)])

	# --- non-planarity and triangle mismatch per quad, per band ------------------
	_log("")
	_log("== quad twist (deg between its own two triangles) and normal-vs-radial ==")
	for key: int in heights:
		var height: float = float(key) / 1000.0
		var list: Array = rows[key]
		var worst_twist: float = 0.0
		var worst_radial: float = 90.0
		var worst_quad: int = -1
		for quad: int in list:
			var p0: Vector3 = vertices[quad * 4]
			var p1: Vector3 = vertices[quad * 4 + 1]
			var p2: Vector3 = vertices[quad * 4 + 2]
			var p3: Vector3 = vertices[quad * 4 + 3]
			var n1: Vector3 = (p1 - p0).cross(p2 - p0)
			var n2: Vector3 = (p2 - p0).cross(p3 - p0)
			if n1.length_squared() < 1e-20 or n2.length_squared() < 1e-20:
				continue
			var twist: float = rad_to_deg(n1.normalized().angle_to(n2.normalized()))
			var radial: float = rad_to_deg(normals[quad * 4].angle_to(_radial(p0, p1, p2, p3)))
			if twist > worst_twist:
				worst_twist = twist
				worst_quad = quad
			worst_radial = minf(worst_radial, 90.0 - radial)
		_log("  h=%+.3f: worst twist %.1f deg (quad %d), worst normal %.1f deg off outward" % [
			height, worst_twist, worst_quad, worst_radial,
		])

	# --- per-pleat depth: are the ten pleats actually the same? -------------------
	for band_height: float in [-0.072, -0.115, -0.150]:
		_log("")
		_log("== per-pleat swing at h=%+.3f m (peak radius - deepest radius, mm) ==" % band_height)
		var parts: PackedStringArray = PackedStringArray()
		for pleat: int in PLEATS:
			var low_angle: float = TAU * float(pleat) / float(PLEATS)
			var high_angle: float = TAU * float(pleat + 1) / float(PLEATS)
			var widest: float = 0.0
			var deepest: float = 999.0
			for quad: int in quads:
				var centre: Vector3 = _centre(vertices, quad)
				if absf(centre.y * BONE_SCALE - band_height) > 0.008:
					continue
				var raw: float = wrapf(atan2(centre.x, centre.z), 0.0, TAU)
				if raw < low_angle or raw >= high_angle:
					continue
				var radius: float = _radius(centre) * BONE_SCALE
				widest = maxf(widest, radius)
				deepest = minf(deepest, radius)
			parts.append("p%d %.1f" % [pleat, (widest - deepest) * 1000.0])
		_log("  %s" % ", ".join(parts))

	# --- hem silhouette ----------------------------------------------------------
	_log("")
	_log("== hem ring: per-column radius / height (the silhouette the eye reads) ==")
	var hem_columns: Dictionary = {}
	for quad: int in quads:
		for corner: int in 4:
			var vertex: Vector3 = vertices[quad * 4 + corner]
			var y: float = vertex.y * BONE_SCALE
			if y > -0.1635:
				continue
			var key: int = int(round(wrapf(atan2(vertex.x, vertex.z), 0.0, TAU) * 200.0))
			if not hem_columns.has(key):
				hem_columns[key] = {"y": y, "r": _radius(vertex) * BONE_SCALE}
	var keys: Array = hem_columns.keys()
	keys.sort()
	var report: PackedStringArray = PackedStringArray()
	for key: int in keys:
		var entry: Dictionary = hem_columns[key]
		report.append("%.1f:%.1f" % [rad_to_deg(float(key) / 200.0), (float(entry["y"]) + 0.1743) * 1000.0])
	_log("  angle:height-above-lowest (mm): %s" % ", ".join(report))


func _normal_tag(normal: Vector3) -> String:
	var up: float = normal.dot(Vector3.UP)
	var out: float = Vector2(normal.x, normal.z).length()
	return "up%+.2f out%.2f" % [up, out]


func _centre(vertices: PackedVector3Array, quad: int) -> Vector3:
	return (vertices[quad * 4] + vertices[quad * 4 + 1] + vertices[quad * 4 + 2] + vertices[quad * 4 + 3]) * 0.25


func _radius(vertex: Vector3) -> float:
	return sqrt(vertex.x * vertex.x + vertex.z * vertex.z)


func _radial(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> Vector3:
	var centroid: Vector3 = (p0 + p1 + p2 + p3) * 0.25
	return Vector3(centroid.x, 0.0, centroid.z).normalized()


func _find_named(node: Node, target: String) -> Node:
	if String(node.name).to_lower() == target.to_lower():
		return node
	for child: Node in node.get_children():
		var found: Node = _find_named(child, target)
		if found != null:
			return found
	return null
