extends "res://scripts/preview/girl_skirt_refine/back_panel_capture.gd"
## READ-ONLY parameter sweep for the back-panel weight field. Headless, no rendering.
##
## The full harness renders 64 shots per run; this probe only measures, so a dozen weight
## fields can be scored in seconds for BOTH things that matter:
##   * leg points left outside the fabric (coverage), split front / side / back,
##   * pleat deformation (edge stretch and squeeze), plus how far the hem travels.
##
## Run:  Godot.exe --headless --path <project> \
##           res://scenes/preview/girl_skirt_refine/DeformProbe.tscn

const SLEEVE_LABELS: Array[String] = [
	"production", "b_only",
	"back0.55/0.10", "back0.35/0.18", "back0.45/0.22", "back0.30/0.22",
	"fb0.45/0.22", "fb0.60/0.26", "fb0.45/0.34",
]


func _run_stages() -> void:
	_girl = _make_avatar("girl", "Girl", 0.0)
	add_child(_girl)
	await _frames(6)
	_skirt = _find_named(_girl, "Skirt") as Node3D
	_anim = _find_anim(_girl)
	_skeleton = MEASURE_SCRIPT.find_skeleton(_girl)
	if _skirt == null or _anim == null or _skeleton == null:
		_fail("probe: missing skirt, AnimationPlayer or Skeleton3D")
		return
	_anim.speed_scale = 0.0

	print("")
	print("   sleeve             total  front   side   back   worst    stretch  squeeze  hem low   hem high")
	var mirror: Node3D = _production_mirror()
	_report("production", await _probe("production", mirror))

	for sleeve: Dictionary in _sleeves():
		var node: Node3D = await _install_v3(sleeve["design"], String(sleeve["label"]))
		if node == null:
			continue
		_builder = node
		_report(String(sleeve["label"]), await _probe(String(sleeve["label"]), _surface_for(node)))
	print("")
	print("PROBE DONE")


## One measurement pass: coverage plus deformation, in a single pose loop.
func _probe(label: String, evaluator: Node3D) -> Dictionary:
	var stats: Dictionary = {
		"count": 0, "front": 0, "side": 0, "back": 0, "worst": 0.0,
		"stretch": 0.0, "squeeze": 1.0, "hem_low": 0.0, "hem_high": -1.0, "worst_pose": "",
	}
	for pose: Dictionary in POSES:
		var clip: String = _pick_clip(_anim, pose["clips"])
		if clip == "":
			continue
		_anim.play(clip)
		_anim.seek(_anim.get_animation(clip).length * float(pose["fraction"]), true)
		await _frames(2)
		var points: PackedVector3Array = _leg_points(_girl, _skirt)
		var result: Dictionary = _penetration(points, evaluator)
		stats["count"] = int(stats["count"]) + int(result["count"])
		stats["front"] = int(stats["front"]) + int(result["count_front"])
		stats["side"] = int(stats["side"]) + int(result["count_side"])
		stats["back"] = int(stats["back"]) + int(result["count_back"])
		if float(result["worst"]) > float(stats["worst"]):
			stats["worst"] = float(result["worst"])
			stats["worst_pose"] = String(pose["label"])
		if _builder != null:
			var rest: Array = _builder.call("rest_rows")
			var now: Array = _builder.call("deformed_rows")
			var pose_low: float = 0.0
			for row_index: int in now.size():
				for column: int in (now[row_index] as Array).size():
					var point: Vector3 = now[row_index][column]
					if not point.is_finite():
						continue
					pose_low = minf(pose_low, point.y)
					var next: int = (column + 1) % (now[row_index] as Array).size()
					stats["stretch"] = maxf(float(stats["stretch"]), _edge_ratio(
						rest, now, row_index, column, row_index, next
					))
					stats["squeeze"] = minf(float(stats["squeeze"]), _edge_ratio(
						rest, now, row_index, column, row_index, next
					))
					if row_index + 1 < now.size():
						stats["stretch"] = maxf(float(stats["stretch"]), _edge_ratio(
							rest, now, row_index, column, row_index + 1, column
						))
						stats["squeeze"] = minf(float(stats["squeeze"]), _edge_ratio(
							rest, now, row_index, column, row_index + 1, column
						))
			stats["hem_low"] = minf(float(stats["hem_low"]), pose_low)
			stats["hem_high"] = maxf(float(stats["hem_high"]), pose_low)
	return stats


func _report(label: String, stats: Dictionary) -> void:
	print("   %-18s %5d  %5d  %5d  %5d  %5.1f  %6.2fx  %6.2fx  %+.4f  %+.4f   (%s)" % [
		label, int(stats["count"]), int(stats["front"]), int(stats["side"]),
		int(stats["back"]), float(stats["worst"]) * 1000.0,
		float(stats["stretch"]), float(stats["squeeze"]),
		float(stats["hem_low"]), float(stats["hem_high"]), str(stats["worst_pose"]),
	])


func _surface_for(node: Node3D) -> Node3D:
	var surface: GridSurface = GridSurface.new()
	_builder = node
	return surface


## The weight fields to compare. Candidate B widths throughout, because Stage 2 pairs the
## skinning with the widening; `b_only` isolates what the widening alone buys.
func _sleeves() -> Array:
	return [
		{"label": "b_only", "design": _design(1.09, 1.04, _skin_off())},
		{"label": "back0.55/0.10", "design": _design(1.09, 1.04, _field(0.55, 0.0, 0.10, 0.005, -0.075))},
		{"label": "back0.35/0.18", "design": _design(1.09, 1.04, _field(0.35, 0.0, 0.18, 0.015, -0.110))},
		{"label": "back0.45/0.22", "design": _design(1.09, 1.04, _field(0.45, 0.0, 0.22, 0.015, -0.110))},
		{"label": "back0.30/0.22", "design": _design(1.09, 1.04, _field(0.30, 0.0, 0.22, 0.015, -0.110))},
		{"label": "fb0.45/0.22", "design": _design(1.09, 1.04, _field(0.45, 0.45, 0.22, 0.015, -0.110))},
		{"label": "fb0.60/0.26", "design": _design(1.09, 1.04, _field(0.60, 0.60, 0.26, 0.015, -0.110))},
		{"label": "fb0.45/0.34", "design": _design(1.09, 1.04, _field(0.45, 0.45, 0.34, 0.015, -0.110))},
	]


func _field(
	back: float, front: float, side_ramp: float, height_start: float, height_full: float
) -> Dictionary:
	return {
		"enabled": true,
		"back_max": back,
		"back_start": 0.10,
		"back_full": 0.82,
		"front_max": front,
		"front_start": 0.12,
		"front_full": 0.80,
		"height_start": height_start,
		"height_full": height_full,
		"side_ramp": side_ramp,
	}
