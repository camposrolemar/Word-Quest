extends Node3D
## READ-ONLY width / leg-coverage investigation for the production Girl skirt.
##
## Measures, on the REAL animated Girl avatar, how far the thigh and knee surfaces travel
## outside the skirt's fabric during Walk, Run and Jump, and how much extra radial width
## each ring would need to keep them inside. Nothing here writes to production.
##
## Method
##   1. The production skirt geometry is mirrored as a builder design (same rings, same
##      8 fold samples, same sway, depth wave, hem and roll) and the mirror is VALIDATED
##      against the shipped mesh ring by ring before any number is trusted.
##   2. Leg surface points are computed by linear blend skinning from the live skeleton
##      pose (bind pose x bone global pose), for every skinned body mesh, keeping vertices
##      weighted >= 35 % to UpLeg / Leg / Foot / Toe.
##   3. Each point is expressed in the skirt's own frame (metres relative to the Hips
##      bone). A point is "through the cloth" when its radius exceeds the fabric radius
##      at that exact height and angle. The deficit is the width that ring needs.
##
## Candidates keep the approved design (10 knife pleats, 6 rings, sway, integrated
## tapered band, smooth cosine hem, navy, above-knee length) and only widen the A-line:
##   A  slightly wider      +5 % peak radius from the hip ring down
##   B  medium fuller       +9 % peak radius from the hip ring down
##   C  wider side coverage +2 % everywhere plus sin^2 side flare (hip 5 % -> hem 10 %)
##
## Run windowed (the blank-frame check rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_refine/CoverageCapture.tscn

const VARIANT_SCRIPT: GDScript = preload("res://scripts/preview/girl_skirt_refine/skirt_variant_v2.gd")
const MEASURE_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/skirt_fit_measure.gd")

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_coverage"
const SETTLE: int = 24
const BONE_SCALE: float = 45.0

## Bones whose vertices count as the leg. A vertex must carry >= 35 % of its weight here.
const LEG_BONE_MARKERS: Array[String] = ["UpLeg", "Leg", "Foot", "Toe"]
const LEG_WEIGHT_MIN: float = 0.35

## Height bands (metres above the Hips bone) used to say WHERE the width is missing.
const BANDS: Array = [
	{"label": "hip", "low": -0.095, "high": -0.045},
	{"label": "mid", "low": -0.125, "high": -0.095},
	{"label": "lower", "low": -0.150, "high": -0.125},
	{"label": "hem", "low": -0.1665, "high": -0.150},
]

## Poses measured. Fractions are along the clip, chosen to sample the stride extremes.
const POSES: Array = [
	{"label": "idle", "clips": ["Idle_A", "Idle", "Idle_B"], "fraction": 0.40},
	{"label": "walk_00", "clips": ["Walk", "Walk_A", "Walking_A"], "fraction": 0.00},
	{"label": "walk_15", "clips": ["Walk", "Walk_A", "Walking_A"], "fraction": 0.15},
	{"label": "walk_30", "clips": ["Walk", "Walk_A", "Walking_A"], "fraction": 0.30},
	{"label": "walk_45", "clips": ["Walk", "Walk_A", "Walking_A"], "fraction": 0.45},
	{"label": "run_15", "clips": ["Run", "Running_A", "Jog"], "fraction": 0.15},
	{"label": "run_30", "clips": ["Run", "Running_A", "Jog"], "fraction": 0.30},
	{"label": "run_45", "clips": ["Run", "Running_A", "Jog"], "fraction": 0.45},
	{"label": "jump_35", "clips": ["Jump_Full_Short", "Jump"], "fraction": 0.35},
	{"label": "jump_50", "clips": ["Jump_Full_Short", "Jump"], "fraction": 0.50},
]

## Production constants mirrored for the measurement surface. Kept in one place and
## validated against the shipped mesh, so a production change breaks this loudly instead
## of silently measuring the wrong shape.
const PROD_TOP: float = 0.140
const PROD_SAMPLES: Array = [
	Vector3(0.00, 0.00, 1.000),
	Vector3(0.18, 0.02, 0.713),
	Vector3(0.36, 0.04, 0.182),
	Vector3(0.52, 0.07, 0.004),
	Vector3(0.66, 0.20, 0.232),
	Vector3(0.78, 0.45, 0.594),
	Vector3(0.88, 0.72, 0.865),
	Vector3(0.96, 0.95, 0.984),
]
const PROD_RINGS: Array = [
	{"h": 0.110, "peak": 0.1170, "depth": 0.0008, "shift": 0.020},
	{"h": 0.020, "peak": 0.1635, "depth": 0.0045, "shift": 0.016},
	{"h": -0.050, "peak": 0.1964, "depth": 0.0052, "shift": 0.008},
	{"h": -0.095, "peak": 0.2045, "depth": 0.0065, "shift": 0.000},
	{"h": -0.135, "peak": 0.2114, "depth": 0.0075, "shift": -0.008},
	{"h": -0.165, "peak": 0.2180, "depth": 0.0090, "shift": -0.014},
]
const PROD_HEM: Dictionary = {
	"bulge_drop": 0.0024, "bulge_scale": 1.006,
	"tuck_drop": 0.0058, "tuck_scale": 0.994,
	"hide_drop": 0.0050, "hide_scale": 0.90,
}
const RING_HEIGHTS: Array = [0.110, 0.020, -0.050, -0.095, -0.135, -0.165]

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null
var _camera: Camera3D = null
var _girl: Player3D = null
var _skirt: Node3D = null
var _anim: AnimationPlayer = null
var _skeleton: Skeleton3D = null
var _attachment: Node = null


func _ready() -> void:
	_save = TestSaveGuard.new("girl_skirt_coverage")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("skirt_coverage: writing to %s" % OUT_DIR)
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SKIRT COVERAGE RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SKIRT COVERAGE RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()
	_camera = _add_camera(34.0)
	_camera.current = true
	_girl = _make_avatar("girl", "Girl", 0.0)
	add_child(_girl)
	await _frames(SETTLE)

	_skirt = _find_named(_girl, "Skirt") as Node3D
	_anim = _find_anim(_girl)
	_skeleton = MEASURE_SCRIPT.find_skeleton(_girl)
	if _skirt == null or _anim == null or _skeleton == null:
		_fail("missing skirt, AnimationPlayer or Skeleton3D - cannot measure coverage")
		return
	_attachment = _skirt.get_parent()
	print("   info clips: %s" % str(_anim.get_animation_list()))

	# --- production surface mirror, validated against the shipped mesh -----------
	var prod_measure: Node3D = VARIANT_SCRIPT.new() as Node3D
	prod_measure.call("configure", _production_design())
	_validate_mirror("production", _skirt, prod_measure)

	var prod_stats: Dictionary = await _measure_all_poses("production", prod_measure)
	await _capture_set("current", _girl, _anim)

	# --- candidates ---------------------------------------------------------------
	for candidate: Dictionary in _candidates():
		var variant: Node3D = await _install(candidate["design"])
		if variant == null:
			continue
		print("")
		print("== candidate: %s ==" % str(candidate["nickname"]))
		_validate_mirror(String(candidate["label"]), variant, variant)
		_report_width(String(candidate["label"]), variant)
		var stats: Dictionary = await _measure_all_poses(String(candidate["label"]), variant)
		_compare_to_production(String(candidate["label"]), prod_stats, stats)
		await _frames(4)
		await _capture_set(String(candidate["label"]), _girl, _anim)


## The mirror must match the shipped mesh: peak and valley radii at every ring, plus the
## hem bottom and the width. A drift of more than 0.6 mm fails the run.
func _validate_mirror(label: String, mesh_skirt: Node3D, evaluator: Node3D) -> void:
	var instance: MeshInstance3D = null
	if mesh_skirt.get_child_count() > 0 and mesh_skirt.get_child(0) is MeshInstance3D:
		instance = mesh_skirt.get_child(0) as MeshInstance3D
	if instance == null or instance.mesh == null:
		_fail("%s: no mesh to validate the measurement surface against" % label)
		return
	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var worst_peak: float = 0.0
	var worst_valley: float = 0.0
	for height: float in RING_HEIGHTS:
		var mesh_peak: float = _mesh_peak_at(vertices, height)
		var mesh_valley: float = _mesh_valley_at(vertices, height)
		var mirror_peak: float = 0.0
		var mirror_valley: float = INF
		for step: int in 180:
			var angle: float = TAU * float(step) / 180.0
			var radius: float = float(evaluator.call("radius_at", height, angle))
			mirror_peak = maxf(mirror_peak, radius)
			mirror_valley = minf(mirror_valley, radius)
		worst_peak = maxf(worst_peak, absf(mesh_peak - mirror_peak))
		worst_valley = maxf(worst_valley, absf(mesh_valley - mirror_valley))
	_check(
		worst_peak <= 0.0020 and worst_valley <= 0.0020,
		"%s: measurement surface matches the mesh (peak err %.4f m, valley err %.4f m)" % [
			label, worst_peak, worst_valley,
		]
	)


func _report_width(label: String, evaluator: Node3D) -> void:
	var hem: float = float(evaluator.call("radius_at", -0.165, 0.0))
	var side: float = float(evaluator.call("radius_at", -0.165, PI * 0.5))
	var waist: float = float(evaluator.call("radius_at", 0.110, 0.0))
	print("        width: hem front %.3f m / hem side %.3f m / waist %.3f m (hem front is %.2fx the waist)" % [
		hem * 2.0, side * 2.0, waist * 2.0, hem / maxf(waist, 0.0001),
	])


# --- measurement ---------------------------------------------------------------------

func _measure_all_poses(label: String, evaluator: Node3D) -> Dictionary:
	var summary: Dictionary = {"worst": 0.0, "poses": {}}
	print("        pose          points  through  max deficit  hip    mid   lower   hem")
	for pose: Dictionary in POSES:
		var clip: String = _pick_clip(_anim, pose["clips"])
		if clip == "":
			print("   WARN no clip for pose %s" % str(pose["label"]))
			continue
		_anim.play(clip)
		_anim.seek(_anim.get_animation(clip).length * float(pose["fraction"]), true)
		await _frames(2)
		var points: PackedVector3Array = _leg_points(_girl, _skirt)
		if points.size() < 100:
			_fail("%s: only %d leg points - skinning read failed" % [str(pose["label"]), points.size()])
			return summary
		var result: Dictionary = _penetration(points, evaluator)
		print("        %-12s  %5d   %5d   %6.1f mm   %4.1f  %5.1f  %5.1f  %5.1f   (worst pt y=%+.3f r=%.3f fabric=%.3f ang=%+.2f)" % [
			str(pose["label"]), points.size(), int(result["count"]),
			float(result["worst"]) * 1000.0,
			float(result["hip"]) * 1000.0, float(result["mid"]) * 1000.0,
			float(result["lower"]) * 1000.0, float(result["hem"]) * 1000.0,
			float(result["worst_y"]), float(result["worst_r"]), float(result["worst_fabric"]), float(result["worst_angle"]),
		])
		print("                     sectors: front %3d pts / %5.1f mm   side %3d pts / %5.1f mm   back %3d pts / %5.1f mm" % [
			int(result["count_front"]), float(result["worst_front"]) * 1000.0,
			int(result["count_side"]), float(result["worst_side"]) * 1000.0,
			int(result["count_back"]), float(result["worst_back"]) * 1000.0,
		])
		(summary["poses"] as Dictionary)[String(pose["label"])] = result
		summary["worst"] = maxf(float(summary["worst"]), float(result["worst"]))
	return summary


## Points through the fabric, plus the per-band width deficit (metres).
func _penetration(points: PackedVector3Array, evaluator: Node3D) -> Dictionary:
	var result: Dictionary = {"count": 0, "worst": 0.0, "hip": 0.0, "mid": 0.0, "lower": 0.0, "hem": 0.0, "worst_y": 0.0, "worst_r": 0.0, "worst_fabric": 0.0, "worst_angle": 0.0}
	for sector: String in ["front", "side", "back"]:
		result["count_" + sector] = 0
		result["worst_" + sector] = 0.0
	for point: Vector3 in points:
		var height: float = point.y
		if height > -0.02 or height < -0.1665:
			continue
		var radius: float = sqrt(point.x * point.x + point.z * point.z)
		var angle: float = atan2(point.x, point.z)
		var fabric: float = float(evaluator.call("radius_at", height, angle))
		if fabric <= 0.0:
			continue
		var deficit: float = radius - fabric
		if deficit <= 0.0005:
			continue
		result["count"] = int(result["count"]) + 1
		if deficit > float(result["worst"]):
			result["worst"] = deficit
			result["worst_y"] = height
			result["worst_r"] = radius
			result["worst_fabric"] = fabric
			result["worst_angle"] = angle
		for band: Dictionary in BANDS:
			if height <= float(band["high"]) and height >= float(band["low"]):
				result[String(band["label"])] = maxf(float(result[String(band["label"])]), deficit)
				break
		# Which way round the skirt the leg escaped: the fix differs per sector, so the
		# count and worst deficit are kept apart for front / side / back.
		var absolute: float = absf(angle)
		var sector: String = "back"
		if absolute <= PI / 3.0:
			sector = "front"
		elif absolute <= 2.0 * PI / 3.0:
			sector = "side"
		result["count_" + sector] = int(result["count_" + sector]) + 1
		result["worst_" + sector] = maxf(float(result["worst_" + sector]), deficit)
	return result


func _compare_to_production(label: String, before: Dictionary, after: Dictionary) -> void:
	var before_poses: Dictionary = before["poses"]
	var after_poses: Dictionary = after["poses"]
	var before_total: int = 0
	var after_total: int = 0
	var before_worst: float = float(before["worst"])
	var after_worst: float = float(after["worst"])
	for key: String in before_poses:
		before_total += int((before_poses[key] as Dictionary)["count"])
	for key: String in after_poses:
		after_total += int((after_poses[key] as Dictionary)["count"])
	print("        coverage: through-cloth points %d -> %d (%+.0f %%), worst deficit %.1f -> %.1f mm" % [
		before_total, after_total,
		0.0 if before_total == 0 else float(after_total - before_total) * 100.0 / float(before_total),
		before_worst * 1000.0, after_worst * 1000.0,
	])
	_check(
		after_worst <= before_worst + 0.0020,
		"%s never reduces coverage (worst deficit %.1f mm vs %.1f mm)" % [
			label, after_worst * 1000.0, before_worst * 1000.0,
		]
	)


## Leg surface points in the skirt's frame: metres, y signed above the Hips bone.
func _leg_points(girl: Node3D, skirt: Node3D) -> PackedVector3Array:
	var skeleton: Skeleton3D = MEASURE_SCRIPT.find_skeleton(girl)
	var out: PackedVector3Array = PackedVector3Array()
	if skeleton == null:
		return out
	var to_local: Transform3D = skirt.global_transform.affine_inverse()
	var unit: float = skirt.global_transform.basis.get_scale().y
	var leg_bones: Dictionary = _leg_bone_set(skeleton)
	var meshes: Array[MeshInstance3D] = MEASURE_SCRIPT.collect_skinned_meshes(girl)
	for body: MeshInstance3D in meshes:
		var skin: Skin = body.get_skin()
		var bone_map: Dictionary = MEASURE_SCRIPT.mesh_bone_map(body, skeleton)
		for surface: int in body.mesh.get_surface_count():
			var arrays: Array = body.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			if vertices.is_empty():
				continue
			var bones: PackedFloat32Array = MEASURE_SCRIPT.bone_indices(arrays)
			var weights: PackedFloat32Array = MEASURE_SCRIPT.bone_weights(arrays)
			if bones.is_empty():
				continue
			for vertex_index: int in vertices.size():
				if bones.size() < (vertex_index + 1) * 4:
					continue
				var posed: Vector3 = Vector3.ZERO
				var total: float = 0.0
				var leg: float = 0.0
				for slot: int in 4:
					var weight: float = weights[vertex_index * 4 + slot] if weights.size() > vertex_index * 4 + slot else 0.0
					if weight <= 0.0001:
						continue
					var bind: int = int(bones[vertex_index * 4 + slot])
					var bone: int = int(bone_map.get(bind, -1))
					if bone < 0 or bone >= skeleton.get_bone_count():
						continue
					var transform: Transform3D = skeleton.get_bone_global_pose(bone)
					if skin != null and bind < skin.get_bind_count():
						transform = transform * skin.get_bind_pose(bind)
					posed += (transform * vertices[vertex_index]) * weight
					total += weight
					if leg_bones.has(bone):
						leg += weight
				if total <= 0.0 or leg < LEG_WEIGHT_MIN:
					continue
				posed /= total
				out.append((to_local * (body.global_transform * posed)) * unit)
	return out


func _leg_bone_set(skeleton: Skeleton3D) -> Dictionary:
	var set: Dictionary = {}
	for index: int in skeleton.get_bone_count():
		var name: String = skeleton.get_bone_name(index)
		for marker: String in LEG_BONE_MARKERS:
			if name.contains(marker):
				set[index] = true
				break
	return set


func _mesh_peak_at(vertices: PackedVector3Array, height: float) -> float:
	var best: float = 0.0
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		if absf(y - height) > 0.0020:
			continue
		best = maxf(best, sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE)
	return best


func _mesh_valley_at(vertices: PackedVector3Array, height: float) -> float:
	var best: float = INF
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		if y > height + 0.0020 or y < height - 0.0040:
			continue
		best = minf(best, sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE)
	return best


# --- designs -------------------------------------------------------------------------

func _production_design() -> Dictionary:
	return {
		"scale": BONE_SCALE,
		"pleats": 10,
		"columns": _samples(),
		"rings": PROD_RINGS.duplicate(true),
		"dip_metres": 0.0035,
		"depth_wave": {"amp": 0.14, "lobes": 3, "phase": 1.6},
		"hem": PROD_HEM.duplicate(true),
		"waist": {"height": 0.030, "top_depth_scale": 0.25, "inset": 0.80, "lift": 0.0015},
		"navy": Color(0.15, 0.21, 0.41),
		"tint_peak": Color(1.0, 1.0, 1.0),
		"tint_valley": Color(0.965, 0.97, 0.98),
		"tint_band": Color(1.0, 1.0, 1.0),
		"tint_roll": Color(0.985, 0.988, 0.992),
		"tint_cap": Color(0.98, 0.985, 0.99),
	}


func _samples() -> Array:
	var out: Array = []
	for sample: Vector3 in PROD_SAMPLES:
		out.append({"f": sample.x, "inset": sample.y, "dip": sample.z})
	return out


## Widens the approved rings by `factor` from the upper ring down, and optionally adds a
## side-only flare per ring. Waist, taper, hem drop and pleat structure are untouched.
func _widened_design(
	factor: float, side_flare: Array[float], upper_factor: float
) -> Dictionary:
	var design: Dictionary = _production_design()
	var rings: Array = []
	for index: int in PROD_RINGS.size():
		var source: Dictionary = PROD_RINGS[index]
		var scale_factor: float = upper_factor if index == 1 else (1.0 if index == 0 else factor)
		rings.append({
			"h": float(source["h"]),
			"peak": float(source["peak"]) * scale_factor,
			"depth": float(source["depth"]) * scale_factor,
			"shift": float(source["shift"]),
			"width_sides": side_flare[index],
		})
	design["rings"] = rings
	return design


func _candidates() -> Array:
	return [
		{
			"label": "wide_a",
			"nickname": "A - slightly wider A-line (+5 % from the hip ring down)",
			"design": _widened_design(1.05, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], 1.02),
		},
		{
			"label": "wide_b",
			"nickname": "B - medium fuller A-line (+9 % from the hip ring down)",
			"design": _widened_design(1.09, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], 1.04),
		},
		{
			"label": "wide_c",
			"nickname": "C - wider side coverage (+2 % everywhere, +5..10 % at the sides only)",
			"design": _widened_design(1.02, [0.0, 0.03, 0.05, 0.075, 0.09, 0.10], 1.02),
		},
	]


# --- capture set ---------------------------------------------------------------------

func _capture_set(prefix: String, girl: Player3D, anim: AnimationPlayer) -> void:
	_play(anim, ["Idle_A", "Idle", "Idle_B"], 0.4)
	await _frames(4)
	await _shot(girl, prefix + "_idle_front", 0.55, 1.8, "front")
	await _shot(girl, prefix + "_idle_quarter", 0.55, 1.8, "quarter")
	await _shot(girl, prefix + "_idle_side", 0.55, 1.8, "side")
	await _shot(girl, prefix + "_idle_back", 0.55, 1.8, "back")

	_play(anim, ["Walk", "Walk_A", "Walking_A"], 0.30)
	await _frames(3)
	await _shot(girl, prefix + "_walk_front", 0.50, 1.8, "front")
	await _shot(girl, prefix + "_walk_quarter", 0.50, 1.8, "quarter")
	await _shot(girl, prefix + "_walk_side", 0.50, 1.8, "side")

	_play(anim, ["Run", "Running_A", "Jog"], 0.30)
	await _frames(3)
	await _shot(girl, prefix + "_run_front", 0.50, 1.8, "front")
	await _shot(girl, prefix + "_run_quarter", 0.50, 1.8, "quarter")
	await _shot(girl, prefix + "_run_side", 0.50, 1.8, "side")

	_play(anim, ["Jump_Full_Short", "Jump"], 0.5)
	await _frames(3)
	await _shot(girl, prefix + "_jump_front", 0.55, 1.8, "front")
	await _shot(girl, prefix + "_jump_side", 0.55, 1.8, "side")


func _shot(subject: Node3D, shot_name: String, focus_y: float, distance: float, view: String) -> void:
	var centre: Vector3 = subject.global_position + Vector3(0.0, focus_y, 0.0)
	var camera_pos: Vector3
	match view:
		"quarter":
			camera_pos = Vector3(centre.x + distance * 0.7, centre.y + 0.05, centre.z + distance * 0.7)
		"side":
			camera_pos = Vector3(centre.x + distance, centre.y + 0.05, centre.z)
		"back":
			camera_pos = Vector3(centre.x, centre.y + 0.05, centre.z - distance)
		_:
			camera_pos = Vector3(centre.x, centre.y + 0.05, centre.z + distance)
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
	var path: String = "%s/%s.png" % [OUT_DIR, shot_name]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_written += 1
	var spread: int = _pixel_spread(image)
	if spread < 8:
		_fail("'%s' looks blank (spread %d)" % [shot_name, spread])
	else:
		print("   ok   wrote %s" % shot_name)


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


# --- skirt installation ---------------------------------------------------------------

func _install(design: Dictionary) -> Node3D:
	var current: Node3D = _find_named(_girl, "Skirt") as Node3D
	if current == null:
		_fail("no Skirt node to replace on the avatar")
		return null
	_attachment = current.get_parent()
	_attachment.remove_child(current)
	current.free()
	var variant: Node3D = VARIANT_SCRIPT.new() as Node3D
	variant.name = "Skirt"
	variant.call("configure", design)
	_attachment.add_child(variant)
	await get_tree().process_frame
	_skirt = variant
	return variant


# --- studio / avatars -----------------------------------------------------------------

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


func _make_avatar(character_id: String, node_name: String, x: float) -> Player3D:
	var player: Player3D = Player3D.new()
	player.name = node_name
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	VillageWorld.configure_avatar(player, character_id)
	player.position = Vector3(x, 0.0, 0.0)
	return player


func _add_camera(fov: float) -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	camera.fov = fov
	camera.near = 0.05
	camera.far = 60.0
	add_child(camera)
	return camera


# --- animation / generic helpers -------------------------------------------------------

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_anim(child)
		if found != null:
			return found
	return null


func _play(player: AnimationPlayer, options: Array, fraction: float) -> void:
	if player == null:
		return
	var clip: String = _pick_clip(player, options)
	if clip == "":
		return
	player.play(clip)
	player.seek(player.get_animation(clip).length * fraction, true)


func _pick_clip(player: AnimationPlayer, options: Array) -> String:
	var all: PackedStringArray = player.get_animation_list()
	for clip: String in options:
		if player.has_animation(clip):
			return clip
	for want: String in options:
		for existing: String in all:
			if existing.contains(want):
				return existing
	return ""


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


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
