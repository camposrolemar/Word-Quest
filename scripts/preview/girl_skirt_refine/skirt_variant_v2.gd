extends Node3D
## READ-ONLY PREVIEW builder (v2) - never wired into production.
##
## Extends the Design B preview builder with the three refinements under investigation:
##
##   * folding: the pleat is sampled at 8 columns whose INSETS spread the depth turn over
##     more facets, so the fold shoulders are soft instead of one hard crease, and the
##     fold position can drift per ring (`shift`, in pleat fractions) so the crease lines
##     are not mechanically parallel.
##   * hem: every column carries its own `dip` weight, so the hemline follows a smooth
##     curve instead of the old 0 / 0.03 / 0.06 / 1.4 / 1.75 mm staircase.
##   * waist: an optional PLEATED waistband that continues the skirt's own columns, has no
##     proud radius, uses the fabric tint, and closes the top with an annulus whose outer
##     edge IS the pleated top row - so there is no open annulus and no smooth circle
##     standing outside the pleats.
##
## Design keys (lengths in world metres, heights signed above the Hips bone):
##   pleats          int
##   columns         Array[Dictionary]  {"f": pleat fraction, "inset": 0..1 depth,
##                                      "dip": 0..1 hem drop weight}
##   rings           Array[Dictionary]  {"h", "peak", "depth", "shift", "width_sides"}
##                                     width_sides widens a ring toward the sides only
##                                     (radius x (1 + k * sin^2(angle))), so side coverage
##                                     can grow without ballooning front and back
##   dip_metres      float             hem drop at dip weight 1.0
##   depth_wave      Dictionary        {"amp", "lobes", "phase"}: per-pleat depth
##                                     multiplier 1 - amp * (0.5 + 0.5 sin(...)), so a
##                                     pleat is never deeper than the approved value
##   hem             Dictionary        rolled hem scales/drops (same keys as v1)
##   waist           Dictionary        {"height", "top_depth_scale", "inset", "lift"}
##   navy, tint_*    Color
##   scale           float

const DEFAULT_SCALE: float = 45.0
const DEGENERATE_EPSILON_SQ: float = 1e-24

var _design: Dictionary = {}
var _built: bool = false
## Row table cache: `radius_at` is called per measured vertex, so the row list must not be
## rebuilt on every lookup.
var _rows_cache: Array = []


func configure(design: Dictionary) -> void:
	_design = design
	_rows_cache.clear()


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

	var samples: Array = _design.get("columns", [])
	var rings: Array = _rings()
	if samples.is_empty() or rings.is_empty():
		return ArrayMesh.new()
	var pleats: int = int(_design.get("pleats", 10))
	var count: int = samples.size() * pleats

	var grid: Array = []
	for row_index: int in rings.size():
		var row: Array = []
		for column_index: int in count:
			row.append(_point(rings[row_index], column_index, samples))
		grid.append(row)

	var tint_peak: Color = _colour("tint_peak", Color.WHITE)
	var tint_valley: Color = _colour("tint_valley", Color(0.965, 0.97, 0.98))
	var tint_band: Color = _colour("tint_band", Color.WHITE)
	var tint_roll: Color = _colour("tint_roll", Color(0.985, 0.988, 0.992))
	var tint_cap: Color = _colour("tint_cap", Color(0.87, 0.88, 0.92))

	for row_index: int in rings.size() - 1:
		# The row's `zone` names the strip that BEGINS at it and runs down to the next row.
		var zone: String = String((rings[row_index] as Dictionary).get("zone", "body"))
		for column_index: int in count:
			var next: int = (column_index + 1) % count
			var p0: Vector3 = grid[row_index][column_index]
			var p1: Vector3 = grid[row_index][next]
			var p2: Vector3 = grid[row_index + 1][next]
			var p3: Vector3 = grid[row_index + 1][column_index]
			var c0: Color = tint_peak.lerp(tint_valley, float(_sample_at(column_index, samples)["inset"]))
			var c1: Color = tint_peak.lerp(tint_valley, float(_sample_at(next, samples)["inset"]))
			match zone:
				"band":
					c0 = tint_band
					c1 = tint_band
				"roll":
					c0 = tint_roll
					c1 = tint_roll
			_quad(vertices, normals, colours, indices, p0, p1, p2, p3, c0, c1, c1, c0)

	# Closed top: the cap's outer edge is the pleated band top row itself, so no open
	# annulus is left facing the sky and no smooth circle stands outside the pleats.
	var waist: Dictionary = _design.get("waist", {})
	var outer: Dictionary = rings[0]
	var lift: float = float(waist.get("lift", 0.0015))
	var inset: float = float(waist.get("inset", 0.80))
	for column_index: int in count:
		var next: int = (column_index + 1) % count
		var p0: Vector3 = grid[0][column_index]
		var p1: Vector3 = grid[0][next]
		var p2: Vector3 = _scaled_point(grid[0][next], inset, float(outer["h"]) + lift)
		var p3: Vector3 = _scaled_point(grid[0][column_index], inset, float(outer["h"]) + lift)
		_quad_explicit(vertices, normals, colours, indices, p0, p1, p2, p3,
			Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, tint_cap, tint_cap, tint_cap, tint_cap)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Band top, the six approved profile rings, then the three rolled-hem rings. `zone` names
## the strip that STARTS at this row, so the band top row tints the band strip below it.
func _rings() -> Array:
	if not _rows_cache.is_empty():
		return _rows_cache
	var rings: Array = []
	var waist: Dictionary = _design.get("waist", {})
	var body: Array = _design.get("rings", [])
	if body.is_empty():
		return rings
	var first: Dictionary = body[0]
	if float(waist.get("height", 0.0)) > 0.0:
		rings.append({
			"h": float(first["h"]) + float(waist.get("height", 0.030)),
			"peak": float(first["peak"]),
			"depth": float(first["depth"]) * float(waist.get("top_depth_scale", 0.25)),
			"shift": float(first.get("shift", 0.0)),
			"zone": "band",
			"dip": false,
		})
	for index: int in body.size():
		var source: Dictionary = body[index]
		var is_hem: bool = index == body.size() - 1
		rings.append({
			"h": float(source["h"]),
			"peak": float(source["peak"]),
			"depth": float(source["depth"]),
			"shift": float(source.get("shift", 0.0)),
			# The hem row starts the rolled-hem strip below it, and only the hem and the
			# roll rows carry the hem drop.
			"zone": "roll" if is_hem else "body",
			"dip": is_hem,
		})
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
			"shift": float(hem["shift"]),
			"zone": "roll",
			"dip": true,
		})
	# The roll rows are scaled per row, exactly as in v1.
	for index: int in range(rings.size() - 3, rings.size()):
		rings[index]["scale"] = float(steps[index - (rings.size() - 3)]["scale"])
	_rows_cache = rings
	return rings


## One surface point: pleat column angle (with this row's sway), peak radius, inset depth
## (with the per-pleat wave), and the hem drop for the hem rings only.
func _point(ring: Dictionary, column_index: int, samples: Array) -> Vector3:
	var sample: Dictionary = _sample_at(column_index, samples)
	var pleats: int = int(_design.get("pleats", 10))
	var pleat: float = floorf(float(column_index) / float(samples.size()))
	pleat = clampf(pleat, 0.0, float(pleats) - 1.0)
	var angle: float = TAU * (pleat + float(sample["f"]) + float(ring.get("shift", 0.0))) / float(pleats)
	var scale: float = float(ring.get("scale", 1.0))
	var depth: float = float(ring["depth"]) * scale * _depth_multiplier(pleat, pleats)
	# Side-only flare: sin^2 is 1 at the sides (angle 90/270 deg) and 0 at front/back.
	var side: float = float(ring.get("width_sides", 0.0)) * sin(angle) * sin(angle)
	var flare: float = 1.0 + side
	var radius: float = (float(ring["peak"]) * scale - 2.0 * depth * float(sample["inset"])) * flare
	var drop: float = 0.0
	if bool(ring.get("dip", false)):
		drop = float(_design.get("dip_metres", 0.0)) * float(sample["dip"])
	return _at(float(ring["h"]) - drop, radius, angle)


## The per-pleat sample at a global column index.
func _sample_at(column_index: int, samples: Array) -> Dictionary:
	return samples[column_index % samples.size()] as Dictionary


## Per-pleat depth multiplier in [1 - amp, 1]. Never deeper than the approved design, so
## the coverage margin can only grow.
func _depth_multiplier(pleat: float, pleats: int) -> float:
	var wave: Dictionary = _design.get("depth_wave", {})
	var amp: float = float(wave.get("amp", 0.0))
	if amp <= 0.0:
		return 1.0
	var lobes: float = float(wave.get("lobes", 3))
	var phase: float = float(wave.get("phase", 0.0))
	var theta: float = TAU * pleat / float(pleats)
	return 1.0 - amp * (0.5 + 0.5 * sin(lobes * theta + phase))


func _at(height: float, radius: float, angle: float) -> Vector3:
	var r: float = _l(radius)
	return Vector3(r * sin(angle), _l(height), r * cos(angle))


## Same point pulled toward the axis, used by the closed top annulus.
func _scaled_point(point: Vector3, inset: float, height: float) -> Vector3:
	return Vector3(point.x * inset, _l(height), point.z * inset)


## Fabric radius (world metres) at a height and angle, using the SAME rows, columns and
## insets the mesh is built from. Used by the coverage measurement so the test surface is
## the surface the mesh actually has, not a separate approximation.
##
## Height is clamped to the fabric span: above the waist it returns the top row, below the
## hem row it returns the hem row, and the rolled edge itself is ignored.
func radius_at(height: float, angle: float) -> float:
	var rows: Array = _rings()
	var samples: Array = _design.get("columns", [])
	if rows.is_empty() or samples.is_empty():
		return 0.0
	var pleats: int = int(_design.get("pleats", 10))
	var top: float = float((rows[0] as Dictionary)["h"])
	if height >= top:
		return _radius_in_row(rows[0], angle, samples, pleats)
	var bottom_index: int = rows.size() - 1
	for index: int in rows.size():
		if String((rows[index] as Dictionary).get("zone", "")) == "roll":
			bottom_index = index
			break
	var bottom: float = float((rows[bottom_index] as Dictionary)["h"])
	if height <= bottom:
		return _radius_in_row(rows[bottom_index], angle, samples, pleats)
	for index: int in bottom_index:
		var upper: Dictionary = rows[index]
		var lower: Dictionary = rows[index + 1]
		var h_hi: float = float(upper["h"])
		var h_lo: float = float(lower["h"])
		if height <= h_hi and height >= h_lo:
			var t: float = 0.0
			if h_hi > h_lo:
				t = (h_hi - height) / (h_hi - h_lo)
			return lerpf(
				_radius_in_row(upper, angle, samples, pleats),
				_radius_in_row(lower, angle, samples, pleats),
				t
			)
	return _radius_in_row(rows[bottom_index], angle, samples, pleats)


## Cheapest fabric radius on a row, for early rejection of points deep inside the skirt.
func min_radius_in_row(row: Dictionary) -> float:
	var samples: Array = _design.get("columns", [])
	var pleats: int = int(_design.get("pleats", 10))
	if samples.is_empty():
		return 0.0
	var best: float = INF
	var shift: float = float(row.get("shift", 0.0))
	for pleat: int in pleats:
		for sample_index: int in samples.size():
			var sample: Dictionary = samples[sample_index]
			var angle: float = TAU * (float(pleat) + float(sample["f"]) + shift) / float(pleats)
			best = minf(best, _column_radius(row, sample, float(pleat), angle, pleats))
	return best


func _radius_in_row(row: Dictionary, angle: float, samples: Array, pleats: int) -> float:
	var shift: float = float(row.get("shift", 0.0))
	var wrapped: float = wrapf(angle, 0.0, TAU)
	var previous_angle: float = 0.0
	var previous_radius: float = 0.0
	var first_angle: float = 0.0
	var first_radius: float = 0.0
	var assigned: bool = false
	for pleat: int in pleats + 1:
		var loop_pleat: int = pleat % pleats
		for sample_index: int in samples.size():
			var sample: Dictionary = samples[sample_index]
			var column_angle: float = TAU * (float(loop_pleat) + float(sample["f"]) + shift) / float(pleats)
			var column_angle_wrapped: float = wrapf(column_angle, 0.0, TAU)
			var column_radius: float = _column_radius(row, sample, float(loop_pleat), column_angle, pleats)
			if not assigned:
				first_angle = column_angle_wrapped
				first_radius = column_radius
				assigned = true
			elif column_angle_wrapped >= wrapped:
				if column_angle_wrapped <= previous_angle:
					return column_radius
				var span: float = column_angle_wrapped - previous_angle
				var t: float = 0.0 if span <= 0.0 else (wrapped - previous_angle) / span
				return lerpf(previous_radius, column_radius, t)
			previous_angle = column_angle_wrapped
			previous_radius = column_radius
	# Wrapped past the last column: interpolate into the first one.
	var wrap_span: float = (TAU - previous_angle) + first_angle
	var wrap_t: float = 0.0 if wrap_span <= 0.0 else (wrapped - previous_angle) / wrap_span
	return lerpf(previous_radius, first_radius, wrap_t)


func _column_radius(
	row: Dictionary, sample: Dictionary, pleat: float, angle: float, pleats: int
) -> float:
	var scale: float = float(row.get("scale", 1.0))
	var depth: float = float(row["depth"]) * scale * _depth_multiplier(pleat, pleats)
	var side: float = float(row.get("width_sides", 0.0)) * sin(angle) * sin(angle)
	var flare: float = 1.0 + side
	return (float(row["peak"]) * scale - 2.0 * depth * float(sample["inset"])) * flare


func _quad(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color
) -> void:
	var normal: Vector3 = (p1 - p0).cross(p3 - p0)
	if normal.length_squared() < DEGENERATE_EPSILON_SQ:
		normal = (p2 - p0).cross(p3 - p0)
	if normal.length_squared() < DEGENERATE_EPSILON_SQ:
		return
	normal = normal.normalized()
	var hint: Vector3 = _outward_hint((p0 + p1 + p2 + p3) * 0.25)
	if normal.dot(hint) < 0.0:
		normal = -normal
	_quad_explicit(vertices, normals, colours, indices, p0, p1, p2, p3,
		normal, normal, normal, normal, c0, c1, c2, c3)


func _quad_explicit(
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


func _outward_hint(point: Vector3) -> Vector3:
	var radial: Vector3 = Vector3(point.x, 0.0, point.z)
	if radial.length_squared() < 1e-12:
		return Vector3.UP
	return radial.normalized()


func _l(metres: float) -> float:
	return metres / float(_design.get("scale", DEFAULT_SCALE))


func _colour(key: String, fallback: Color) -> Color:
	var value: Variant = _design.get(key)
	if value is Color:
		return value as Color
	return fallback
