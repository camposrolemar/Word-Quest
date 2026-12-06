extends Node3D
## READ-ONLY mockups: the shipped skirt against three fuller / softer proposals.
##
## The production file `scripts/gameplay/player/girl_skirt.gd` is never touched. `current`
## is the real `GirlSkirt` instance built through `VillageWorld.configure_avatar`; each
## proposal is installed from `skirt_variant_v2.gd` on the same production avatar, with the
## same rig, material, navy, waistband, hem roll, pleat count and length, differing only in
## the ring radii (width) and - for option C - the pleat cross-section.
##
## Every subject prints its ring radii, its measured width and its fold angles, so the
## options are compared on numbers, not on impressions.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_slim/WidthOptionsCapture.tscn

const VARIANT_SCRIPT: GDScript = preload("res://scripts/preview/girl_skirt_refine/skirt_variant_v2.gd")

const OUT_ROOT: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_width"
const SETTLE: int = 24
const BONE_SCALE: float = 45.0
const PLEATS: int = 10

## The shipped P4 profile anchors (world metres, heights signed above the Hips bone).
const HEIGHTS: Array = [0.110, 0.020, -0.050, -0.095, -0.135, -0.165]
const PEAKS: Array = [0.1170, 0.1635, 0.1964, 0.2045, 0.2114, 0.2180]
const DEPTHS: Array = [0.0008, 0.0045, 0.0052, 0.0065, 0.0075, 0.0090]
const SHIFTS: Array = [0.020, 0.016, 0.008, 0.0, -0.008, -0.014]
const PLEAT_PHASE: float = 0.5

## The shipped cross-section (also the production P4 one): x = pleat fraction, y = inset
## toward the valley, z = hem-drop weight. The whole depth turns over a handful of facets,
## which is what gives each pleat a hard edge.
const SHIPPED_COLUMNS: Array = [
	Vector3(0.00, 0.00, 1.000),
	Vector3(0.18, 0.02, 0.713),
	Vector3(0.36, 0.04, 0.182),
	Vector3(0.52, 0.07, 0.004),
	Vector3(0.64, 0.18, 0.232),
	Vector3(0.75, 0.42, 0.594),
	Vector3(0.84, 0.70, 0.865),
	Vector3(0.90, 0.95, 0.984),
]

## Option C keeps the shipped fold DEPTH and the shipped peak/valley radii - only the path
## between them changes. The knots below are the shipped table's own landmarks (the same
## inset values, addressed by pleat fraction); the last two are pulled in (0.42 at 0.72,
## 0.58 at 0.76 instead of 0.42 at 0.75, 0.70 at 0.84, 0.95 at 0.90) so the fabric returns
## to the peak over 24 % of the pleat instead of 10 %, and a monotone cubic is fitted
## through them and sampled at 14 columns. Every corner of the shipped piecewise table
## becomes a smooth curve, so the facet normals step by roughly a third instead of 71 deg,
## while the peak radius, the valley radius and the fold depth are unchanged.
const SOFT_KNOT_F: Array = [0.00, 0.18, 0.36, 0.52, 0.64, 0.72, 0.76, 1.00]
const SOFT_KNOT_INSET: Array = [0.00, 0.02, 0.04, 0.07, 0.18, 0.42, 0.58, 0.00]
const SOFT_COLUMNS: int = 14

var _failures: int = 0
var _written: int = 0
var _camera: Camera3D = null
var _anim: AnimationPlayer = null
var _girl: Player3D = null
var _attachment: Node = null
var _out_dir: String = OUT_ROOT


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_ROOT)
	await get_tree().process_frame
	await _run()
	print("")
	if _failures == 0:
		print("WIDTH OPTIONS RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("WIDTH OPTIONS RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()
	_camera = _add_camera()
	_camera.current = true
	_girl = _make_avatar("girl", "Girl")
	add_child(_girl)
	await _frames(SETTLE)
	_anim = _find_anim(_girl)
	if _anim == null:
		_fail("no AnimationPlayer")
		return
	var skirt: Node3D = _find_named(_girl, "Skirt") as Node3D
	if skirt == null:
		_fail("no production skirt")
		return
	_attachment = skirt.get_parent()

	var current: Dictionary = {
		"label": "current",
		"note": "shipped P4 production mesh (read-only)",
	}
	await _subject(current, skirt)

	for option: Dictionary in _options():
		var variant: Node3D = await _install(option["design"])
		if variant == null:
			continue
		await _subject(option, variant)
		await _frames(2)


## width_gain is the multiplier applied to every anchor peak except the waistband one, so
## the blouse tuck keeps its exact radius while the skirt below it gains fullness.
func _options() -> Array:
	return [
		{
			"label": "a_slight",
			"note": "shipped pleats, +5 %% width below the waist",
			"design": _design(0.05, 1.0, SHIPPED_COLUMNS),
		},
		{
			"label": "b_medium",
			"note": "shipped pleats, +10 %% width below the waist",
			"design": _design(0.10, 1.0, SHIPPED_COLUMNS),
		},
		{
			"label": "c_soft",
			"note": "+7 %% width, 14-column smoothed cross-section, same fold depth",
			"design": _design(0.07, 1.0 / _soft_max_inset(), _soft_columns()),
		},
	]


## The smoothed cross-section for option C, sampled at SOFT_COLUMNS fractions of a pleat.
## The hem-drop weight is the periodic cosine, so the hemline stays one continuous curve.
func _soft_columns() -> Array:
	var columns: Array = []
	for index: int in SOFT_COLUMNS:
		var f: float = float(index) / float(SOFT_COLUMNS)
		columns.append(Vector3(f, _soft_inset(f), 0.5 * (1.0 + cos(TAU * f))))
	print("  option C cross-section (f, inset, hem-drop weight):")
	for column: Vector3 in columns:
		print("    f %.4f  inset %.4f  dip %.4f" % [column.x, column.y, column.z])
	print("    deepest inset %.4f (the shipped table reaches 0.95)" % _soft_max_inset())
	return columns


func _soft_max_inset() -> float:
	var deepest: float = 0.0
	for index: int in 64:
		deepest = maxf(deepest, _soft_inset(float(index) / 64.0))
	return deepest


## Shape-preserving cubic through the shipped inset knots, in pleat fractions. Both ends
## are turning points, so the tangents there are zero: the crease becomes a rounded ridge
## instead of a one-facet wall.
func _soft_inset(f: float) -> float:
	var count: int = SOFT_KNOT_F.size()
	if f <= 0.0:
		return 0.0
	if f >= 1.0:
		return 0.0
	var segment: int = count - 2
	for index: int in count - 1:
		if f >= float(SOFT_KNOT_F[index]) and f <= float(SOFT_KNOT_F[index + 1]):
			segment = index
			break
	var h0: float = float(SOFT_KNOT_F[segment])
	var h1: float = float(SOFT_KNOT_F[segment + 1])
	var y0: float = float(SOFT_KNOT_INSET[segment])
	var y1: float = float(SOFT_KNOT_INSET[segment + 1])
	var slope: float = (y1 - y0) / (h1 - h0)
	var m0: float = clampf(_tangent(SOFT_KNOT_F, SOFT_KNOT_INSET, segment), -3.0 * absf(slope), 3.0 * absf(slope))
	var m1: float = clampf(_tangent(SOFT_KNOT_F, SOFT_KNOT_INSET, segment + 1), -3.0 * absf(slope), 3.0 * absf(slope))
	# The crease at f = 0 / 1.0 is a turning point of the table, so both seam tangents are
	# zero: the fold closes on a rounded ridge rather than on a corner.
	if segment == 0:
		m0 = 0.0
	if segment == count - 2:
		m1 = 0.0
	var t: float = (f - h0) / (h1 - h0)
	var t2: float = t * t
	var t3: float = t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * y0 + (t3 - 2.0 * t2 + t) * (h1 - h0) * m0 \
		+ (-2.0 * t3 + 3.0 * t2) * y1 + (t3 - t2) * (h1 - h0) * m1


func _design(width_gain: float, depth_scale: float, columns: Array) -> Dictionary:
	var peaks: Array = []
	var depths: Array = []
	for index: int in PEAKS.size():
		# The waistband anchor keeps its approved radius: the blouse tuck is fitted to it.
		var gain: float = 1.0 if index == 0 else 1.0 + width_gain
		peaks.append(float(PEAKS[index]) * gain)
		depths.append(float(DEPTHS[index]) * depth_scale)
	var samples: Array = []
	for column: Vector3 in columns:
		samples.append({"f": column.x, "inset": column.y, "dip": column.z})
	return {
		"scale": BONE_SCALE,
		"pleats": PLEATS,
		"columns": samples,
		"rings": _resampled_rings(peaks, depths),
		"dip_metres": 0.0035,
		"depth_wave": {"amp": 0.0, "lobes": 3, "phase": 1.6},
		"hem": {
			"bulge_drop": 0.0024, "bulge_scale": 1.006,
			"tuck_drop": 0.0058, "tuck_scale": 0.994,
			"hide_drop": 0.0050, "hide_scale": 0.90,
		},
		"waist": {"height": 0.030, "top_depth_scale": 0.25, "inset": 0.80, "lift": 0.0015},
		"navy": Color(0.15, 0.21, 0.41),
		"tint_peak": Color(1.0, 1.0, 1.0),
		"tint_valley": Color(0.965, 0.97, 0.98),
		"tint_band": Color(1.0, 1.0, 1.0),
		"tint_roll": Color(0.985, 0.988, 0.992),
		"tint_cap": Color(0.98, 0.985, 0.99),
	}


## The six anchors plus a row every 15 mm, exactly as production resamples them, so the
## mockup has the same row count, the same anchors and the same smooth hip transition.
func _resampled_rings(peaks: Array, depths: Array) -> Array:
	var top: float = float(HEIGHTS[0])
	var bottom: float = float(HEIGHTS[HEIGHTS.size() - 1])
	var heights: Array = [top]
	var cursor: float = top
	while cursor > bottom + 0.00001:
		cursor = maxf(bottom, cursor - 0.015)
		heights.append(cursor)
	for index: int in range(1, HEIGHTS.size() - 1):
		var anchor: float = float(HEIGHTS[index])
		var present: bool = false
		for height: float in heights:
			if absf(height - anchor) < 0.0001:
				present = true
				break
		if not present:
			heights.append(anchor)
	heights.sort()
	heights.reverse()
	var rows: Array = []
	for height: float in heights:
		rows.append({
			"h": height,
			"peak": _monotone(peaks, height),
			"depth": _monotone(depths, height),
			"shift": _monotone(SHIFTS, height) + PLEAT_PHASE,
		})
	return rows


## Shape-preserving cubic (Fritsch-Carlson tangents) through (HEIGHTS, values). The height
## table descends, so the maths runs on a reversed, ascending copy.
func _monotone(values: Array, height: float) -> float:
	var xs: Array = []
	var ys: Array = []
	for index: int in range(HEIGHTS.size() - 1, -1, -1):
		xs.append(float(HEIGHTS[index]))
		ys.append(float(values[index]))
	var count: int = xs.size()
	if height <= float(xs[0]):
		return float(ys[0])
	if height >= float(xs[count - 1]):
		return float(ys[count - 1])
	var segment: int = 0
	for index: int in count - 1:
		if height >= float(xs[index]) and height <= float(xs[index + 1]):
			segment = index
			break
	var h0: float = float(xs[segment])
	var h1: float = float(xs[segment + 1])
	var y0: float = float(ys[segment])
	var y1: float = float(ys[segment + 1])
	var slope: float = (y1 - y0) / (h1 - h0)
	var m0: float = clampf(_tangent(xs, ys, segment), -3.0 * absf(slope), 3.0 * absf(slope))
	var m1: float = clampf(_tangent(xs, ys, segment + 1), -3.0 * absf(slope), 3.0 * absf(slope))
	var t: float = (height - h0) / (h1 - h0)
	var t2: float = t * t
	var t3: float = t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * y0 + (t3 - 2.0 * t2 + t) * (h1 - h0) * m0 \
		+ (-2.0 * t3 + 3.0 * t2) * y1 + (t3 - t2) * (h1 - h0) * m1


func _tangent(xs: Array, ys: Array, index: int) -> float:
	var count: int = xs.size()
	if index == 0:
		return (float(ys[1]) - float(ys[0])) / (float(xs[1]) - float(xs[0]))
	if index == count - 1:
		return (float(ys[count - 1]) - float(ys[count - 2])) / (float(xs[count - 1]) - float(xs[count - 2]))
	var left: float = (float(ys[index]) - float(ys[index - 1])) / (float(xs[index]) - float(xs[index - 1]))
	var right: float = (float(ys[index + 1]) - float(ys[index])) / (float(xs[index + 1]) - float(xs[index]))
	if left * right <= 0.0:
		return 0.0
	return (left + right) * 0.5


func _install(design: Dictionary) -> Node3D:
	for child: Node in _attachment.get_children():
		if String(child.name).to_lower() == "skirt":
			_attachment.remove_child(child)
			child.free()
	var variant: Node3D = VARIANT_SCRIPT.new() as Node3D
	variant.name = "Skirt"
	variant.call("configure", design)
	_attachment.add_child(variant)
	await get_tree().process_frame
	return variant


# --- measurement ---------------------------------------------------------------------

func _subject(option: Dictionary, skirt: Node3D) -> void:
	var label: String = String(option["label"])
	_out_dir = "%s/%s" % [OUT_ROOT, label]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	print("")
	print("=== %s - %s ===" % [label, String(option.get("note", ""))])
	var instance: MeshInstance3D = _mesh_node(skirt)
	if instance == null:
		_fail("%s: no mesh" % label)
		return
	_report_rings(instance)
	_report_fold(instance)
	await _capture_set(label, skirt)


func _mesh_node(skirt: Node3D) -> MeshInstance3D:
	for child: Node in skirt.get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D
	return null


func _arrays(instance: MeshInstance3D) -> Array:
	if instance.mesh == null or instance.mesh.get_surface_count() == 0:
		return []
	return instance.mesh.surface_get_arrays(0)


## Ring radii actually present in the mesh, read back at the six approved anchor heights.
func _report_rings(instance: MeshInstance3D) -> void:
	var arrays: Array = _arrays(instance)
	if arrays.is_empty():
		_fail("no surface")
		return
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var widest: float = 0.0
	var highest: float = -10.0
	var lowest: float = 10.0
	for vertex: Vector3 in vertices:
		var radius: float = sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE
		widest = maxf(widest, radius)
		highest = maxf(highest, vertex.y * BONE_SCALE)
		lowest = minf(lowest, vertex.y * BONE_SCALE)
	print("  mesh: %d verts, %d tris, height %.4f m, top %+.4f, bottom %+.4f" % [
		vertices.size(), (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3,
		highest - lowest, highest, lowest,
	])
	print("  width: %.4f m overall (2 x %.4f peak radius incl. hem lip), hem width %.4f m" % [
		widest * 2.0, widest, _hem_width(vertices),
	])
	print("  ring radii (peak / valley / width), at the six approved anchor heights:")
	for index: int in HEIGHTS.size():
		var height: float = float(HEIGHTS[index])
		var band: Array = _band_radii(vertices, height)
		if band.is_empty():
			print("    h %+.3f: no row" % height)
			continue
		var peak: float = float(band[0])
		var valley: float = float(band[1])
		print("    h %+.3f: peak %.4f  valley %.4f  depth %.4f  width %.4f m  (ratio to current %.4f)" % [
			height, peak, valley, (peak - valley) * 0.5, peak * 2.0, peak / float(PEAKS[index]),
		])
	# Length and tuck invariants: identical in every subject, so only width may differ.
	if absf((highest - lowest) - 0.3158) > 0.003:
		_fail("height changed: %.4f m" % (highest - lowest))
	if absf(highest - 0.1415) > 0.003:
		_fail("top edge moved: %+.4f m" % highest)
	if absf(lowest + 0.1743) > 0.003:
		_fail("hem dropped: %+.4f m" % lowest)


## Peak and valley radius (world metres) of the row nearest a height.
func _band_radii(vertices: PackedVector3Array, height: float) -> Array:
	var best_key: int = 999999
	var radii: Dictionary = {}
	for vertex: Vector3 in vertices:
		var key: int = int(round(vertex.y * BONE_SCALE * 1000.0))
		if absf(float(key) / 1000.0 - height) > 0.004:
			continue
		var radius: float = sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE
		if absf(vertex.y * BONE_SCALE - height) < absf(float(best_key) / 1000.0 - height) - 0.0005:
			best_key = key
			radii = {}
		if key == best_key:
			radii[snappedf(radius, 0.00005)] = true
	if radii.is_empty():
		return []
	var sorted: Array = radii.keys()
	sorted.sort()
	return [float(sorted[sorted.size() - 1]), float(sorted[0])]


func _hem_width(vertices: PackedVector3Array) -> float:
	var widest: float = 0.0
	for vertex: Vector3 in vertices:
		if absf(vertex.y * BONE_SCALE + 0.165) > 0.006:
			continue
		widest = maxf(widest, sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE)
	return widest * 2.0


## Face-normal turn between angular neighbours - the same metric the read-only mesh audit
## prints for the shipped skirt, so the option numbers are directly comparable. Body bands
## only: the rolled hem is a deliberate 0.6 mm edge and would dominate the maximum.
func _report_fold(instance: MeshInstance3D) -> void:
	var arrays: Array = _arrays(instance)
	if arrays.is_empty():
		return
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var quads: int = vertices.size() / 4
	var bands: Dictionary = {}
	for quad: int in quads:
		var centre: Vector3 = (vertices[quad * 4] + vertices[quad * 4 + 1]
			+ vertices[quad * 4 + 2] + vertices[quad * 4 + 3]) * 0.25
		var key: int = int(round(centre.y * BONE_SCALE * 1000.0))
		if not bands.has(key):
			bands[key] = []
		(bands[key] as Array).append(quad)
	var worst: float = 0.0
	var worst_height: float = 0.0
	var total: float = 0.0
	var samples: int = 0
	var sharp: int = 0
	var keys: Array = bands.keys()
	keys.sort()
	for key: int in keys:
		var height: float = float(key) / 1000.0
		if height > 0.135 or height < -0.160:
			continue
		var turns: Array = _turns(bands[key], vertices, normals)
		for turn: float in turns:
			total += turn
			samples += 1
			if turn > 30.0:
				sharp += 1
			if turn > worst:
				worst = turn
				worst_height = height
	print("  fold angles (face-normal turn between adjacent columns, body rows only):")
	print("    worst %.1f deg (row h %+.3f), mean %.1f deg, facets turning more than 30 deg: %d" % [
		worst, worst_height, total / maxf(1.0, float(samples)), sharp,
	])
	for height: float in [-0.140, -0.095]:
		var sequence: String = _one_pleat_sequence(bands, vertices, normals, height)
		print("    one pleat at h %+.3f: %s" % [height, sequence])


func _turns(quads: Array, vertices: PackedVector3Array, normals: PackedVector3Array) -> Array:
	var ordered: Array = quads.duplicate()
	ordered.sort_custom(func(a: int, b: int) -> bool:
		return atan2(_centre(vertices, a).x, _centre(vertices, a).z) \
			< atan2(_centre(vertices, b).x, _centre(vertices, b).z))
	var turns: Array = []
	for index: int in ordered.size():
		var current: int = int(ordered[index])
		var following: int = int(ordered[(index + 1) % ordered.size()])
		turns.append(rad_to_deg((normals[current * 4] as Vector3).angle_to(normals[following * 4])))
	return turns


func _one_pleat_sequence(
	bands: Dictionary, vertices: PackedVector3Array, normals: PackedVector3Array, height: float
) -> String:
	var best_key: int = 999999
	for key: int in bands.keys():
		if absf(float(key) / 1000.0 - height) < absf(float(best_key) / 1000.0 - height):
			best_key = key
	var turns: Array = _turns(bands[best_key], vertices, normals)
	# One pleat is (columns per pleat) facets, which is not the same for every subject.
	var per_pleat: int = maxi(1, turns.size() / PLEATS)
	var parts: PackedStringArray = PackedStringArray()
	for index: int in mini(per_pleat, turns.size()):
		parts.append("%.0f" % float(turns[index]))
	return "%d facets: %s" % [per_pleat, ", ".join(parts)]


func _centre(vertices: PackedVector3Array, quad: int) -> Vector3:
	return (vertices[quad * 4] + vertices[quad * 4 + 1]
		+ vertices[quad * 4 + 2] + vertices[quad * 4 + 3]) * 0.25


# --- capture -------------------------------------------------------------------------

func _capture_set(label: String, skirt: Node3D) -> void:
	_out_dir = "%s/%s" % [OUT_ROOT, label]
	# Clip names on the production Kenney rig (probed): Root|Idle, Walk, Root|Run, Root|Jump.
	await _play(["Root|Idle", "Idle_A", "Idle"], 0.30)
	await _shot("idle_front", 0.55, 1.8, "front")
	await _shot("idle_quarter", 0.55, 1.8, "quarter")
	await _shot("idle_side", 0.55, 1.8, "side")
	await _shot("idle_back", 0.55, 1.8, "back")
	await _shot("cu_front_center", 0.50, 0.62, "front", 26.0)
	await _shot("cu_front_left", 0.50, 0.62, "front_left", 26.0)
	await _shot("cu_front_right", 0.50, 0.62, "front_right", 26.0)
	await _shot("cu_hem", 0.42, 0.62, "front", 26.0)
	await _shot("cu_waist_front", 0.640, 0.44, "front", 30.0)
	await _shot("cu_waist_quarter", 0.640, 0.44, "quarter", 30.0)
	await _play(["Walk", "Walk_A", "Walking_A"], 0.30)
	await _shot("walk_front", 0.55, 1.9, "front")
	await _shot("walk_quarter", 0.55, 1.9, "quarter")
	await _play(["Root|Run", "Running_A", "Run"], 0.30)
	await _shot("run_front", 0.55, 1.9, "front")
	await _play(["Root|Jump", "Jump_Full_Short", "Jump"], 0.40)
	await _shot("jump_front", 0.55, 1.9, "front")
	await _shot("jump_side", 0.55, 1.9, "side")


func _shot(shot_name: String, focus_y: float, distance: float, view: String, fov: float = 34.0) -> void:
	_camera.fov = fov
	var centre: Vector3 = _girl.global_position + Vector3(0.0, focus_y, 0.0)
	var camera_pos: Vector3
	match view:
		"quarter":
			camera_pos = centre + Vector3(distance * 0.7, 0.05, distance * 0.7)
		"side":
			camera_pos = centre + Vector3(distance, 0.05, 0.0)
		"back":
			camera_pos = centre + Vector3(0.0, 0.05, -distance)
		"front_left":
			camera_pos = centre + Vector3(distance * 0.42, 0.05, distance * 0.9)
		"front_right":
			camera_pos = centre + Vector3(-distance * 0.42, 0.05, distance * 0.9)
		_:
			camera_pos = centre + Vector3(0.0, 0.05, distance)
	_camera.look_at_from_position(camera_pos, centre, Vector3.UP)
	await _write(shot_name)


func _write(shot_name: String) -> void:
	for settle: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_written += 1
	if _pixel_spread(image) < 8:
		_fail("'%s' looks blank" % shot_name)
	else:
		print("   ok   wrote %s/%s" % [_out_dir.get_file(), shot_name])


func _pixel_spread(image: Image) -> int:
	var low: int = 255
	var high: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				low = mini(low, value)
				high = maxi(high, value)
	return high - low


# --- studio / avatar -------------------------------------------------------------------

func _build_studio() -> void:
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.54, 0.72, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.90, 1.0)
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	ground_mesh.size = Vector2(24.0, 24.0)
	var ground_material: StandardMaterial3D = StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.31, 0.48, 0.22)
	ground_material.roughness = 0.95
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = ground_mesh
	ground.material_override = ground_material
	add_child(ground)


func _make_avatar(character_id: String, node_name: String) -> Player3D:
	var player: Player3D = Player3D.new()
	player.name = node_name
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	VillageWorld.configure_avatar(player, character_id)
	return player


func _add_camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	camera.fov = 34.0
	camera.near = 0.05
	camera.far = 60.0
	add_child(camera)
	return camera


# --- helpers ---------------------------------------------------------------------------

## Stops the player first, so a previous subject's walk/run/jump pose can never leak into
## the next subject's idle shots, and prints what is actually playing when the shutter
## opens, so a mis-labelled pose is visible in the log rather than in the render.
func _play(clips: Array, fraction: float) -> void:
	_anim.stop()
	for clip: String in clips:
		if _anim.has_animation(clip):
			_anim.play(clip)
			_anim.seek(0.0, true)
			await _frames(2)
			_anim.seek(_anim.get_animation(clip).length * fraction, true)
			print("   anim: %s at %.0f%% (len %.2f s)" % [
				clip, fraction * 100.0, _anim.get_animation(clip).length])
			break
	await _frames(4)


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_anim(child)
		if found != null:
			return found
	return null


func _find_named(node: Node, target: String) -> Node:
	if String(node.name).to_lower() == target.to_lower():
		return node
	for child: Node in node.get_children():
		var found: Node = _find_named(child, target)
		if found != null:
			return found
	return null


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
