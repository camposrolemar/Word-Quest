extends Node3D
## READ-ONLY probe for the "slimmer skirt" pass.
##
## Two questions, both answered on the REAL animated Girl avatar:
##   1. How wide is the BODY at each profile ring? That sets the floor for a peak radius -
##      the fabric cannot be narrower than the hips it covers.
##   2. How far do the thighs travel outside the fabric when the rings are slimmed? That is
##      the cost of narrowing, measured exactly like `coverage_capture.gd`.
##
## The production skirt is mirrored as a design (same rings / samples / sway / depth wave /
## hem roll) and that mirror is validated ring-by-ring against the shipped mesh before any
## candidate is compared to it. Nothing here writes to production, and no scene is changed.
##
## Run headless:
##   Godot.exe --headless --path <project> --script res://scripts/preview/girl_skirt_slim/run_probe.gd
## or windowed through SlimProbe.tscn.

const VARIANT_SCRIPT: GDScript = preload("res://scripts/preview/girl_skirt_refine/skirt_variant_v2.gd")
const MEASURE_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/skirt_fit_measure.gd")

const BONE_SCALE: float = 45.0
const SETTLE: int = 24

const RING_HEIGHTS: Array[float] = [0.110, 0.020, -0.050, -0.095, -0.135, -0.165]
const RING_LABELS: Array[String] = ["waist", "upper", "hip", "mid", "lower", "hem"]
## Half-window used to read the body envelope at a ring height.
const RING_WINDOW: float = 0.006

const LEG_BONE_MARKERS: Array[String] = ["UpLeg", "Leg", "Foot", "Toe"]
const LEG_WEIGHT_MIN: float = 0.35
## An arm vertex counts as arm (and is ignored) at this weight.
const ARM_WEIGHT_MIN: float = 0.50

const BANDS: Array = [
	{"label": "hip", "low": -0.095, "high": -0.045},
	{"label": "mid", "low": -0.125, "high": -0.095},
	{"label": "lower", "low": -0.150, "high": -0.125},
	{"label": "hem", "low": -0.1665, "high": -0.150},
]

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

## Pebble-true production profile, mirrored for validation.
const PROD_RINGS: Array = [
	{"h": 0.110, "peak": 0.1170, "depth": 0.0008, "shift": 0.020},
	{"h": 0.020, "peak": 0.1560, "depth": 0.0045, "shift": 0.016},
	{"h": -0.050, "peak": 0.1900, "depth": 0.0052, "shift": 0.008},
	{"h": -0.095, "peak": 0.1935, "depth": 0.0065, "shift": 0.000},
	{"h": -0.135, "peak": 0.1968, "depth": 0.0075, "shift": -0.008},
	{"h": -0.165, "peak": 0.2004, "depth": 0.0090, "shift": -0.014},
]
## The pre-slim profile (approved Design B), kept so the narrowing cost is measured against
## the silhouette the learner actually had before this pass.
const PREVIOUS_PEAKS: Array = [0.1170, 0.1635, 0.1964, 0.2045, 0.2114, 0.2180]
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
const PROD_HEM: Dictionary = {
	"bulge_drop": 0.0024, "bulge_scale": 1.006,
	"tuck_drop": 0.0058, "tuck_scale": 0.994,
	"hide_drop": 0.0050, "hide_scale": 0.90,
}

var _failures: int = 0
var _save: TestSaveGuard = null
var _girl: Player3D = null
var _skirt: Node3D = null
var _anim: AnimationPlayer = null
var _skeleton: Skeleton3D = null


func _ready() -> void:
	_save = TestSaveGuard.new("girl_skirt_slim_probe")
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SLIM PROBE RESULT: PASS")
		get_tree().quit(0)
	else:
		print("SLIM PROBE RESULT: FAIL - %d issue(s)" % _failures)
		get_tree().quit(1)


func _run() -> void:
	_girl = _make_avatar("girl", "Girl")
	add_child(_girl)
	await _frames(SETTLE)
	_skirt = _find_named(_girl, "Skirt") as Node3D
	_anim = _find_anim(_girl)
	_skeleton = MEASURE_SCRIPT.find_skeleton(_girl)
	if _skirt == null or _anim == null or _skeleton == null:
		_fail("missing skirt, AnimationPlayer or Skeleton3D")
		return

	var measurement: Dictionary = MEASURE_SCRIPT.measure(_girl)
	if measurement.is_empty():
		_fail("skirt fit measurement failed")
		return
	print("   body profile: %s" % String(measurement["profile"]))
	print("   knee %+.3f m, pelvis %.3f m @ %+.3f, mid %.3f m, hem %.3f m" % [
		float(measurement["knee_h"]), float(measurement["hip_r"]),
		float(measurement["hip_h"]), float(measurement["mid_r"]), float(measurement["hem_r"]),
	])

	var prod: Node3D = VARIANT_SCRIPT.new() as Node3D
	prod.call("configure", _design(PROD_RINGS))
	_validate_mirror(prod)

	_play("idle", 0.40)
	await _frames(3)
	_report_body_envelope()
	_debug_points(prod)

	await _report_leg_envelope()

	print("")
	print("        ring          body_max   leg_max(max pose)   fabric_peak(prod)")
	for index: int in RING_HEIGHTS.size():
		print("        %-6s %+6.3f      %.4f      %.4f            %.4f" % [
			RING_LABELS[index], RING_HEIGHTS[index],
			_body_max[index], _leg_max[index], float(PROD_RINGS[index]["peak"]),
		])

	print("")
	print("== candidates ==")
	var baseline: Dictionary = await _measure_all_poses("production", prod)
	_report_fabric(prod, "production")
	for candidate: Dictionary in _candidates():
		var variant: Node3D = VARIANT_SCRIPT.new() as Node3D
		variant.call("configure", _design(candidate["rings"]))
		print("")
		print("-- %s --" % String(candidate["label"]))
		_report_fabric(variant, String(candidate["label"]))
		var stats: Dictionary = await _measure_all_poses(String(candidate["label"]), variant)
		_compare(baseline, stats)
		variant.free()


# --- body / leg envelopes -------------------------------------------------------------

var _body_max: Array[float] = []
var _leg_max: Array[float] = []


## Widest body radius in a narrow window around each ring, arms excluded. This is the
## floor any ring's peak radius has to clear.
func _report_body_envelope() -> void:
	_body_max.clear()
	var points: PackedVector3Array = _body_points(false)
	print("")
	print("        body envelope in idle (%d points, arms excluded)" % points.size())
	for index: int in RING_HEIGHTS.size():
		var height: float = RING_HEIGHTS[index]
		var widest: float = 0.0
		var at_angle: float = 0.0
		for point: Vector3 in points:
			if absf(point.y - height) > RING_WINDOW:
				continue
			var radius: float = sqrt(point.x * point.x + point.z * point.z)
			if radius > widest:
				widest = radius
				at_angle = atan2(point.x, point.z)
		_body_max.append(widest)
		print("        %-6s %+6.3f   max radius %.4f m   at %+.0f deg" % [
			RING_LABELS[index], height, widest, rad_to_deg(at_angle),
		])


## Frame sanity dump: a leg point can only exist between the hip joint and the shoe sole, so
## a leg radius far larger than the pelvis means the point frame is wrong, not the skirt.
func _debug_points(evaluator: Node3D) -> void:
	var points: PackedVector3Array = _body_points(true)
	var lowest: float = INF
	var highest: float = -INF
	var widest: float = 0.0
	var widest_point: Vector3 = Vector3.ZERO
	for point: Vector3 in points:
		lowest = minf(lowest, point.y)
		highest = maxf(highest, point.y)
		var radius: float = sqrt(point.x * point.x + point.z * point.z)
		if radius > widest:
			widest = radius
			widest_point = point
	print("        DEBUG idle legs: %d pts, y %+.3f..%+.3f, max radius %.4f at y=%+.3f ang=%+.0f deg" % [
		points.size(), lowest, highest, widest, widest_point.y,
		rad_to_deg(atan2(widest_point.x, widest_point.z)),
	])
	var worst_points: Array = []
	for point: Vector3 in points:
		if point.y > -0.02 or point.y < -0.1665:
			continue
		var radius: float = sqrt(point.x * point.x + point.z * point.z)
		var angle: float = atan2(point.x, point.z)
		var fabric: float = float(evaluator.call("radius_at", point.y, angle))
		var deficit: float = radius - fabric
		if deficit > 0.0:
			worst_points.append({"d": deficit, "y": point.y, "r": radius, "a": rad_to_deg(angle), "f": fabric})
	worst_points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) > float(b["d"]))
	for index: int in mini(5, worst_points.size()):
		var entry: Dictionary = worst_points[index]
		print("        DEBUG through: %.1f mm at y=%+.3f r=%.3f ang=%+.0f fabric=%.3f" % [
			float(entry["d"]) * 1000.0, float(entry["y"]), float(entry["r"]),
			float(entry["a"]), float(entry["f"]),
		])


## Widest leg radius in a narrow window around each ring, over every measured pose.
func _report_leg_envelope() -> void:
	_leg_max.clear()
	for index: int in RING_HEIGHTS.size():
		_leg_max.append(0.0)
	var worst_pose: Array[String] = []
	for index: int in RING_HEIGHTS.size():
		worst_pose.append("")
	print("")
	print("        leg envelope per ring (worst of 10 poses)")
	for pose: Dictionary in POSES:
		var clip: String = _pick_clip(_anim, pose["clips"])
		if clip == "":
			continue
		_anim.play(clip)
		_anim.seek(_anim.get_animation(clip).length * float(pose["fraction"]), true)
		await _frames(2)
		var points: PackedVector3Array = _body_points(true)
		for index: int in RING_HEIGHTS.size():
			var height: float = RING_HEIGHTS[index]
			for point: Vector3 in points:
				if absf(point.y - height) > RING_WINDOW:
					continue
				var radius: float = sqrt(point.x * point.x + point.z * point.z)
				if radius > _leg_max[index]:
					_leg_max[index] = radius
					worst_pose[index] = String(pose["label"])
	for index: int in RING_HEIGHTS.size():
		print("        %-6s %+6.3f   leg radius %.4f m   (%s)" % [
			RING_LABELS[index], RING_HEIGHTS[index], _leg_max[index], worst_pose[index],
		])
	_play("idle", 0.40)
	await _frames(3)


## Body surface points in the skirt's frame. `legs_only` keeps vertices weighted mostly to
## the leg bones; otherwise every non-arm body vertex is kept (pelvis, torso, shorts).
func _body_points(legs_only: bool) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if _skeleton == null or _skirt == null:
		return out
	var to_local: Transform3D = _skirt.global_transform.affine_inverse()
	var unit: float = _skirt.global_transform.basis.get_scale().y
	var leg_bones: Dictionary = _leg_bone_set(_skeleton)
	var arm_bones: Dictionary = MEASURE_SCRIPT._arm_bone_set(_skeleton)
	var meshes: Array[MeshInstance3D] = MEASURE_SCRIPT.collect_skinned_meshes(_girl)
	for body: MeshInstance3D in meshes:
		var skin: Skin = body.get_skin()
		var bone_map: Dictionary = MEASURE_SCRIPT.mesh_bone_map(body, _skeleton)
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
				var arm: float = 0.0
				for slot: int in 4:
					var weight: float = weights[vertex_index * 4 + slot] if weights.size() > vertex_index * 4 + slot else 0.0
					if weight <= 0.0001:
						continue
					var bind: int = int(bones[vertex_index * 4 + slot])
					var bone: int = int(bone_map.get(bind, -1))
					if bone < 0 or bone >= _skeleton.get_bone_count():
						continue
					var transform: Transform3D = _skeleton.get_bone_global_pose(bone)
					if skin != null and bind < skin.get_bind_count():
						transform = transform * skin.get_bind_pose(bind)
					posed += (transform * vertices[vertex_index]) * weight
					total += weight
					if leg_bones.has(bone):
						leg += weight
					if arm_bones.has(bone):
						arm += weight
				if total <= 0.0:
					continue
				if legs_only:
					if leg < LEG_WEIGHT_MIN:
						continue
				elif arm / total >= ARM_WEIGHT_MIN:
					continue
				posed /= total
				out.append((to_local * (body.global_transform * posed)) * unit)
	return out


# --- candidates -----------------------------------------------------------------------

func _candidates() -> Array:
	return [
		{
			"label": "previous bell profile (for the cost comparison)",
			"rings": _rings_with_peaks(PREVIOUS_PEAKS),
		},
	]


## Peak radii overridden, every other approved trait (heights, depths, sway) preserved.
func _rings_with_peaks(peaks: Array) -> Array:
	var rings: Array = []
	for index: int in PROD_RINGS.size():
		var source: Dictionary = PROD_RINGS[index]
		rings.append({
			"h": float(source["h"]),
			"peak": float(peaks[index]),
			"depth": float(source["depth"]),
			"shift": float(source["shift"]),
		})
	return rings


func _design(rings: Array) -> Dictionary:
	return {
		"scale": BONE_SCALE,
		"pleats": 10,
		"columns": _samples(),
		"rings": rings.duplicate(true),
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


func _report_fabric(evaluator: Node3D, label: String) -> void:
	var parts: PackedStringArray = PackedStringArray()
	for index: int in RING_HEIGHTS.size():
		var height: float = RING_HEIGHTS[index]
		parts.append("%s %.4f/%.4f" % [
			RING_LABELS[index],
			float(evaluator.call("radius_at", height, 0.0)),
			float(evaluator.call("radius_at", height, PI * 0.5)),
		])
	print("        %s fabric front/side: %s" % [label, ", ".join(parts)])


func _measure_all_poses(label: String, evaluator: Node3D) -> Dictionary:
	var summary: Dictionary = {"worst": 0.0, "poses": {}, "total": 0}
	print("        pose          points  through  max deficit  hip    mid   lower   hem")
	for pose: Dictionary in POSES:
		var clip: String = _pick_clip(_anim, pose["clips"])
		if clip == "":
			continue
		_anim.play(clip)
		_anim.seek(_anim.get_animation(clip).length * float(pose["fraction"]), true)
		await _frames(2)
		var points: PackedVector3Array = _body_points(true)
		if points.size() < 100:
			_fail("%s: only %d leg points" % [str(pose["label"]), points.size()])
			return summary
		var result: Dictionary = _penetration(points, evaluator)
		print("        %-12s  %5d   %5d   %6.1f mm   %4.1f  %5.1f  %5.1f  %5.1f" % [
			str(pose["label"]), points.size(), int(result["count"]),
			float(result["worst"]) * 1000.0,
			float(result["hip"]) * 1000.0, float(result["mid"]) * 1000.0,
			float(result["lower"]) * 1000.0, float(result["hem"]) * 1000.0,
		])
		(summary["poses"] as Dictionary)[String(pose["label"])] = result
		summary["worst"] = maxf(float(summary["worst"]), float(result["worst"]))
		summary["total"] = int(summary["total"]) + int(result["count"])
	return summary


func _penetration(points: PackedVector3Array, evaluator: Node3D) -> Dictionary:
	var result: Dictionary = {"count": 0, "worst": 0.0, "hip": 0.0, "mid": 0.0, "lower": 0.0, "hem": 0.0}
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
		result["worst"] = maxf(float(result["worst"]), deficit)
		for band: Dictionary in BANDS:
			if height <= float(band["high"]) and height >= float(band["low"]):
				result[String(band["label"])] = maxf(float(result[String(band["label"])]), deficit)
				break
	return result


func _compare(baseline: Dictionary, stats: Dictionary) -> void:
	print("        coverage: through-cloth points %d -> %d, worst deficit %.1f -> %.1f mm" % [
		int(baseline["total"]), int(stats["total"]),
		float(baseline["worst"]) * 1000.0, float(stats["worst"]) * 1000.0,
	])


func _validate_mirror(evaluator: Node3D) -> void:
	var instance: MeshInstance3D = null
	if _skirt.get_child_count() > 0 and _skirt.get_child(0) is MeshInstance3D:
		instance = _skirt.get_child(0) as MeshInstance3D
	if instance == null or instance.mesh == null:
		_fail("no production mesh to validate the mirror against")
		return
	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var worst_peak: float = 0.0
	var worst_valley: float = 0.0
	for height: float in RING_HEIGHTS:
		var peak_err: float = absf(_mesh_peak_at(vertices, height) - _mirror_peak_at(evaluator, height))
		var valley_err: float = absf(_mesh_valley_at(vertices, height) - _mirror_valley_at(evaluator, height))
		worst_peak = maxf(worst_peak, peak_err)
		worst_valley = maxf(worst_valley, valley_err)
	_check(
		worst_peak <= 0.0020 and worst_valley <= 0.0020,
		"measurement surface matches the shipped mesh (peak err %.4f m, valley err %.4f m)" % [
			worst_peak, worst_valley,
		]
	)


func _mirror_peak_at(evaluator: Node3D, height: float) -> float:
	var peak: float = 0.0
	for step: int in 360:
		peak = maxf(peak, float(evaluator.call("radius_at", height, TAU * float(step) / 360.0)))
	return peak


func _mirror_valley_at(evaluator: Node3D, height: float) -> float:
	var valley: float = INF
	for step: int in 360:
		valley = minf(valley, float(evaluator.call("radius_at", height, TAU * float(step) / 360.0)))
	return valley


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


# --- helpers --------------------------------------------------------------------------

func _leg_bone_set(skeleton: Skeleton3D) -> Dictionary:
	var set: Dictionary = {}
	for index: int in skeleton.get_bone_count():
		var name: String = skeleton.get_bone_name(index)
		for marker: String in LEG_BONE_MARKERS:
			if name.contains(marker):
				set[index] = true
				break
	return set


func _play(pose: String, fraction: float) -> void:
	for entry: Dictionary in POSES:
		if String(entry["label"]) == pose:
			var clip: String = _pick_clip(_anim, entry["clips"])
			if clip != "":
				_anim.play(clip)
				_anim.seek(_anim.get_animation(clip).length * fraction, true)
			return


func _pick_clip(player: AnimationPlayer, options: Array) -> String:
	if player == null:
		return ""
	for clip: String in options:
		if player.has_animation(clip):
			return clip
	for want: String in options:
		for existing: String in player.get_animation_list():
			if existing.contains(want):
				return existing
	return ""


func _make_avatar(character_id: String, node_name: String) -> Player3D:
	var player: Player3D = Player3D.new()
	player.name = node_name
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	VillageWorld.configure_avatar(player, character_id)
	return player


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


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
