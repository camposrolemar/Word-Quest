extends Node3D
## READ-ONLY PREVIEW - alternative school-skirt geometry, never wired into production.
##
## Builds one skirt surface from a plain design Dictionary so several candidate shapes can
## be compared on the same production avatar and rig. The production `GirlSkirt` is left
## untouched; the capture harness removes it from the Hips BoneAttachment3D and adds a
## variant there instead, the same non-production pattern `village_gameplay_capture.gd`
## uses for a proposal.
##
## Geometry is authored in Hips-bone-local units: every world-metre number is divided by
## `scale` (the measured 45x attachment scale) exactly once, in `_l()`. Nothing here
## applies a global correction.
##
## Design keys (lengths in world metres, heights signed above the Hips bone):
##   pleats          int                 number of pleats around the skirt
##   samples         Array[Vector2]      per-pleat columns: x = fraction of the pleat
##                                       (0..1), y = inset toward the valley
##                                       (0 = peak radius, 1 = full pleat depth)
##   rings           Array[Dictionary]   pleated body, top to bottom:
##                     h      signed height above the Hips bone
##                     peak   radius at a pleat peak
##                     depth  half peak-to-valley depth
##                     dip    metres the valley columns hang below the peak columns
##   ellipse_z       float               cross-section depth/width ratio
##   smooth_normals  bool                averaged vertex normals instead of flat facets
##   hem             Dictionary          rolled hem below the last ring:
##                     bulge_drop / bulge_scale   outermost roll step
##                     tuck_drop  / tuck_scale    the fold that turns under
##                     hide_drop  / hide_scale    inward underside closing the bottom
##   band            Dictionary          height / proud / taper / inset / lift / segments
##   navy, tint_*    Color               albedo and per-column multipliers
##   scale           float               Hips-local units per metre (45.0)

## Verified uniform scale of the Hips BoneAttachment3D on this rig (match production).
const DEFAULT_SCALE: float = 45.0
## Squared-length guard for zero-area quads in Hips-local units (see girl_skirt.gd).
const DEGENERATE_EPSILON_SQ: float = 1e-24

var _design: Dictionary = {}
var _built: bool = false


## Hands the builder its shape. Must be called before the node enters the tree.
func configure(design: Dictionary) -> void:
	_design = design


func _ready() -> void:
	_build()


func _build() -> void:
	if _built or _design.is_empty():
		return
	_built = true
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = _colour("navy", Color(0.15, 0.21, 0.41))
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "SkirtMesh"
	instance.mesh = _build_mesh()
	instance.material_override = material
	add_child(instance)


func _build_mesh() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()

	var columns: Array = _columns()
	var rings: Array = _body_rings()
	var grid: Array = []
	for ring: Dictionary in rings:
		var row: Array = []
		for column: Dictionary in columns:
			row.append(_point(ring, column))
		grid.append(row)
	var vertex_normals: Array = _vertex_normals(grid) if _flag("smooth_normals") else []

	_add_body(vertices, normals, colours, indices, grid, columns, rings, vertex_normals)
	var waist_h: float = float((rings[0] as Dictionary)["h"])
	var band_r: float = float((rings[0] as Dictionary)["peak"]) + float(
		(_design.get("band", {}) as Dictionary).get("proud", 0.003)
	)
	_add_band(vertices, normals, colours, indices, waist_h, band_r)
	_add_band_cap(vertices, normals, colours, indices, waist_h, band_r)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Angular columns of the pleated surface. Every column is shared by all rings, so the
## pleat wave is straight down the skirt - no spiral seam.
func _columns() -> Array:
	var samples: Array = _design.get("samples", [])
	var pleats: int = int(_design.get("pleats", 12))
	var out: Array = []
	for pleat: int in pleats:
		for sample: Variant in samples:
			var pair: Vector2 = sample as Vector2
			out.append({
				"angle": TAU * (float(pleat) + pair.x) / float(pleats),
				"inset": pair.y,
			})
	return out


## The pleated body rings followed by the derived rolled-hem rings.
func _body_rings() -> Array:
	var rings: Array = []
	for source: Dictionary in _design.get("rings", []):
		rings.append({
			"h": float(source.get("h", 0.0)),
			"peak": float(source.get("peak", 0.1)),
			"depth": float(source.get("depth", 0.0)),
			"dip": float(source.get("dip", 0.0)),
			"scale": 1.0,
			"tint": "body",
		})
	if rings.is_empty():
		return rings
	var hem: Dictionary = rings[rings.size() - 1]
	var roll: Dictionary = _design.get("hem", {})
	var steps: Array = [
		{"drop": roll.get("bulge_drop", 0.0030), "scale": roll.get("bulge_scale", 1.010)},
		{"drop": roll.get("tuck_drop", 0.0058), "scale": roll.get("tuck_scale", 0.992)},
		{"drop": roll.get("hide_drop", 0.0052), "scale": roll.get("hide_scale", 0.86)},
	]
	for step: Dictionary in steps:
		rings.append({
			"h": float(hem["h"]) - float(step["drop"]),
			"peak": float(hem["peak"]),
			"depth": float(hem["depth"]),
			"dip": float(hem["dip"]),
			"scale": float(step["scale"]),
			"tint": "lip",
		})
	return rings


## One surface point: the pleat inset picks peak or valley radius, `scale` shrinks a
## ring for the hem roll, and `dip` lets valley columns hang slightly lower.
func _point(ring: Dictionary, column: Dictionary) -> Vector3:
	var inset: float = float(column["inset"])
	var scale: float = float(ring["scale"])
	var peak: float = float(ring["peak"]) * scale
	var depth: float = float(ring["depth"]) * scale
	var radius: float = peak - 2.0 * depth * inset
	var height: float = float(ring["h"]) - float(ring["dip"]) * inset
	return _ring_point(height, radius, float(column["angle"]))


func _ring_point(height: float, radius: float, angle: float) -> Vector3:
	var r: float = _l(radius)
	return Vector3(r * sin(angle), _l(height), r * cos(angle) * _ellipse())


## Area-weighted vertex normals for the soft-cloth variants: each grid point averages the
## faces around it, so the surface shades as a continuous fabric instead of cardboard
## facets while the silhouette stays low-poly.
func _vertex_normals(grid: Array) -> Array:
	var accum: Array = []
	for row: Array in grid:
		var normal_row: Array = []
		normal_row.resize(row.size())
		normal_row.fill(Vector3.ZERO)
		accum.append(normal_row)
	var rows: int = grid.size()
	var cols: int = (grid[0] as Array).size()
	for ri: int in rows - 1:
		for ci: int in cols:
			var cj: int = (ci + 1) % cols
			var normal: Vector3 = _face_normal(
				grid[ri][ci], grid[ri][cj], grid[ri + 1][cj], grid[ri + 1][ci]
			)
			if normal == Vector3.ZERO:
				continue
			accum[ri][ci] = (accum[ri][ci] as Vector3) + normal
			accum[ri][cj] = (accum[ri][cj] as Vector3) + normal
			accum[ri + 1][cj] = (accum[ri + 1][cj] as Vector3) + normal
			accum[ri + 1][ci] = (accum[ri + 1][ci] as Vector3) + normal
	for ri: int in rows:
		for ci: int in cols:
			var summed: Vector3 = accum[ri][ci]
			if summed.length_squared() < 1e-20:
				summed = _outward_hint(grid[ri][ci])
			accum[ri][ci] = summed.normalized()
	return accum


func _add_body(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	grid: Array,
	columns: Array,
	rings: Array,
	vertex_normals: Array
) -> void:
	var cols: int = columns.size()
	var tint_peak: Color = _colour("tint_peak", Color.WHITE)
	var tint_valley: Color = _colour("tint_valley", Color(0.93, 0.94, 0.96))
	var tint_lip: Color = _colour("tint_lip", Color(0.95, 0.96, 0.98))
	for ri: int in rings.size() - 1:
		var lower: Dictionary = rings[ri + 1]
		var is_roll: bool = String(lower.get("tint", "body")) == "lip"
		for ci: int in cols:
			var cj: int = (ci + 1) % cols
			var p0: Vector3 = grid[ri][ci]
			var p1: Vector3 = grid[ri][cj]
			var p2: Vector3 = grid[ri + 1][cj]
			var p3: Vector3 = grid[ri + 1][ci]
			var flat: Vector3 = _face_normal(p0, p1, p2, p3)
			if flat == Vector3.ZERO:
				continue
			var c0: Color = tint_lip
			var c1: Color = tint_lip
			if not is_roll:
				c0 = tint_peak.lerp(tint_valley, float((columns[ci] as Dictionary)["inset"]))
				c1 = tint_peak.lerp(tint_valley, float((columns[cj] as Dictionary)["inset"]))
			if vertex_normals.is_empty():
				_emit(vertices, normals, colours, indices, p0, p1, p2, p3,
					flat, flat, flat, flat, c0, c1, c1, c0)
			else:
				_emit(vertices, normals, colours, indices, p0, p1, p2, p3,
					vertex_normals[ri][ci], vertex_normals[ri][cj],
					vertex_normals[ri + 1][cj], vertex_normals[ri + 1][ci],
					c0, c1, c1, c0)


## Smooth waistband over the stitched pleat tops, with a closed top annulus buried inside
## the torso so a high camera angle can never see into the skirt.
func _add_band(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	waist_h: float,
	band_r: float
) -> void:
	var band: Dictionary = _design.get("band", {})
	var height: float = float(band.get("height", 0.032))
	var taper: float = float(band.get("taper", 0.002))
	var segments: int = int(band.get("segments", 32))
	var tint: Color = _colour("tint_band", Color(0.90, 0.91, 0.95))
	var top_r: float = band_r - taper
	for segment: int in segments:
		var a0: float = TAU * float(segment) / float(segments)
		var a1: float = TAU * float(segment + 1) / float(segments)
		var p0: Vector3 = _ring_point(waist_h, band_r, a0)
		var p1: Vector3 = _ring_point(waist_h, band_r, a1)
		var p2: Vector3 = _ring_point(waist_h + height, top_r, a1)
		var p3: Vector3 = _ring_point(waist_h + height, top_r, a0)
		var flat: Vector3 = _face_normal(p0, p1, p2, p3)
		if flat == Vector3.ZERO:
			continue
		_emit(vertices, normals, colours, indices, p0, p1, p2, p3,
			flat, flat, flat, flat, tint, tint, tint, tint)


func _add_band_cap(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	waist_h: float,
	band_r: float
) -> void:
	var band: Dictionary = _design.get("band", {})
	var height: float = float(band.get("height", 0.032))
	var taper: float = float(band.get("taper", 0.002))
	var inset: float = float(band.get("inset", 0.80))
	var lift: float = float(band.get("lift", 0.0015))
	var segments: int = int(band.get("segments", 32))
	var tint: Color = _colour("tint_cap", Color(0.87, 0.88, 0.92))
	var outer_r: float = band_r - taper
	var inner_r: float = outer_r * inset
	var cap_h: float = waist_h + height
	for segment: int in segments:
		var a0: float = TAU * float(segment) / float(segments)
		var a1: float = TAU * float(segment + 1) / float(segments)
		var p0: Vector3 = _ring_point(cap_h, outer_r, a0)
		var p1: Vector3 = _ring_point(cap_h, outer_r, a1)
		var p2: Vector3 = _ring_point(cap_h + lift, inner_r, a1)
		var p3: Vector3 = _ring_point(cap_h + lift, inner_r, a0)
		_emit(vertices, normals, colours, indices, p0, p1, p2, p3,
			Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, tint, tint, tint, tint)


## Appends one quad with explicit per-corner normals (flat variants pass the same normal
## four times; soft variants pass the averaged vertex normals).
func _emit(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	n0: Vector3,
	n1: Vector3,
	n2: Vector3,
	n3: Vector3,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color
) -> void:
	var base: int = vertices.size()
	vertices.append(p0)
	vertices.append(p1)
	vertices.append(p2)
	vertices.append(p3)
	normals.append(n0)
	normals.append(n1)
	normals.append(n2)
	normals.append(n3)
	colours.append(c0)
	colours.append(c1)
	colours.append(c2)
	colours.append(c3)
	indices.append(base + 0)
	indices.append(base + 1)
	indices.append(base + 2)
	indices.append(base + 0)
	indices.append(base + 2)
	indices.append(base + 3)


## One shared face normal per quad, oriented away from the skirt's axis.
func _face_normal(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> Vector3:
	var normal: Vector3 = (p1 - p0).cross(p3 - p0)
	if normal.length_squared() < DEGENERATE_EPSILON_SQ:
		normal = (p2 - p0).cross(p3 - p0)
	if normal.length_squared() < DEGENERATE_EPSILON_SQ:
		return Vector3.ZERO
	normal = normal.normalized()
	var hint: Vector3 = _outward_hint((p0 + p1 + p2 + p3) * 0.25)
	if normal.dot(hint) < 0.0:
		normal = -normal
	return normal


func _outward_hint(point: Vector3) -> Vector3:
	var radial: Vector3 = Vector3(point.x, 0.0, point.z)
	if radial.length_squared() < 1e-12:
		return Vector3.UP
	return radial.normalized()


func _l(metres: float) -> float:
	return metres / float(_design.get("scale", DEFAULT_SCALE))


func _ellipse() -> float:
	return float(_design.get("ellipse_z", 1.0))


func _flag(key: String) -> bool:
	return bool(_design.get(key, false))


func _colour(key: String, fallback: Color) -> Color:
	var value: Variant = _design.get(key)
	if value is Color:
		return value as Color
	return fallback
