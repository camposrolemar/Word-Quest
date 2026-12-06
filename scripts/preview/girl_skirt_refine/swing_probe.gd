extends "res://scripts/preview/girl_skirt_refine/deform_probe.gd"
## READ-ONLY parameter sweep for the RIGID SWING FRONT PANEL. Headless, no rendering.
##
## Same coverage measurement as `deform_probe.gd` (points through the fabric by sector),
## but the sleeves are full-weight front panels instead of the rejected 0.55 blends, and
## the deformation audit is split by ZONE so the report says *which* edge tears:
##
##   band      the one-row transition strip from the waist-band top row to the band bottom
##   panel     an edge with BOTH endpoints at full 1.0 weight - rigid, must stay 1.00x
##   edge      a horizontal edge with exactly one endpoint at full weight: the sector seam
##   ramp      any other mixed-weight edge inside the swing sector
##   rigid     an edge with both endpoints on the Hips: must stay 1.00x
##
## Run:  Godot.exe --headless --path <project> \
##           res://scenes/preview/girl_skirt_refine/SwingProbe.tscn

func _run_stages() -> void:
	_girl = _make_avatar("girl", "Girl", 0.0)
	add_child(_girl)
	await _frames(6)
	_skirt = _find_named(_girl, "Skirt") as Node3D
	_anim = _find_anim(_girl)
	_skeleton = MEASURE_SCRIPT.find_skeleton(_girl)
	if _skirt == null or _anim == null or _skeleton == null:
		_fail("swing probe: missing skirt, AnimationPlayer or Skeleton3D")
		return
	_anim.speed_scale = 0.0

	print("")
	print("   sleeve             total  front   side   back   worst    stretch  squeeze  hem low   hem high")
	var mirror: Node3D = _production_mirror()
	_report("production", await _measure("production", mirror, false))

	for sleeve: Dictionary in _sleeves():
		var label: String = String(sleeve["label"])
		var node: Node3D = await _install_v3(sleeve["design"], label)
		if node == null:
			continue
		_builder = node
		var stats: Dictionary = await _measure(label, _surface_for(node), true)
		_report(label, stats)
		print("        peak leg weight %.2f   vertices at full weight %d" % [
			float(node.call("max_leg_weight")), int(stats["full"]),
		])
		_report_zones(label, stats)
	print("")
	print("SWING PROBE DONE")


## One pose loop producing the inherited coverage stats plus per-zone edge deformation.
func _measure(label: String, evaluator: Node3D, deformed: bool) -> Dictionary:
	var stats: Dictionary = {
		"count": 0, "front": 0, "side": 0, "back": 0, "worst": 0.0,
		"stretch": 0.0, "squeeze": 1.0, "hem_low": 0.0, "hem_high": -1.0,
		"worst_pose": "", "zones": {}, "full": 0, "seam": "",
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
		if not deformed or _builder == null:
			continue
		_weigh_edges(stats, String(pose["label"]))
	if deformed and _builder != null:
		for row: Array in _builder.call("weight_rows"):
			for triplet: Vector3 in row:
				if triplet.y + triplet.z >= 0.9999:
					stats["full"] = int(stats["full"]) + 1
	return stats


## Walks every grid edge of the posed fabric and books its stretch / squeeze into a zone.
func _weigh_edges(stats: Dictionary, pose_label: String) -> void:
	var rest: Array = _builder.call("rest_rows")
	var now: Array = _builder.call("deformed_rows")
	var weights: Array = _builder.call("weight_rows")
	if rest.is_empty() or now.is_empty():
		return
	var pose_low: float = 0.0
	for row_index: int in now.size():
		var row: Array = now[row_index]
		for column: int in row.size():
			var point: Vector3 = row[column]
			if not point.is_finite():
				continue
			pose_low = minf(pose_low, point.y)
			var next: int = (column + 1) % row.size()
			_book(stats, pose_label, "h", row_index, column,
				_edge_ratio(rest, now, row_index, column, row_index, next),
				_zone_horizontal(weights, row_index, column, next),
				_edge_lengths(rest, now, row_index, column, row_index, next))
			if row_index + 1 < now.size():
				_book(stats, pose_label, "v", row_index, column,
					_edge_ratio(rest, now, row_index, column, row_index + 1, column),
					_zone_vertical(weights, row_index, column),
					_edge_lengths(rest, now, row_index, column, row_index + 1, column))
	stats["hem_low"] = minf(float(stats["hem_low"]), pose_low)
	stats["hem_high"] = maxf(float(stats["hem_high"]), pose_low)


## Rest and posed length of one edge, in millimetres.
func _edge_lengths(rest: Array, now: Array, row_a: int, col_a: int, row_b: int, col_b: int) -> Vector2:
	var rest_a: Vector3 = rest[row_a][col_a]
	var rest_b: Vector3 = rest[row_b][col_b]
	var now_a: Vector3 = now[row_a][col_a]
	var now_b: Vector3 = now[row_b][col_b]
	return Vector2(rest_a.distance_to(rest_b) * 1000.0, now_a.distance_to(now_b) * 1000.0)


func _book(
	stats: Dictionary, pose_label: String, axis: String, row: int, column: int,
	ratio: float, zone: String, lengths: Vector2
) -> void:
	stats["stretch"] = maxf(float(stats["stretch"]), ratio)
	stats["squeeze"] = minf(float(stats["squeeze"]), ratio)
	var zones: Dictionary = stats["zones"]
	if not zones.has(zone):
		zones[zone] = {"stretch": 0.0, "squeeze": 1.0, "where": "", "pinch": ""}
	var zone_stats: Dictionary = zones[zone]
	var detail: String = "%s %s r%d c%d %.1f->%.1f mm %.2fx" % [
		pose_label, axis, row, column, lengths.x, lengths.y, ratio,
	]
	if ratio > float(zone_stats["stretch"]):
		zone_stats["stretch"] = ratio
		zone_stats["where"] = detail
		zones[zone] = zone_stats
		if zone == "band" or zone == "edge" or zone == "ramp":
			stats["seam"] = detail
	if ratio < float(zone_stats["squeeze"]):
		zone_stats["squeeze"] = ratio
		zone_stats["pinch"] = detail
		zones[zone] = zone_stats


func _leg_share(weights: Array, row: int, column: int) -> float:
	var triplet: Vector3 = weights[row][column]
	return triplet.y + triplet.z


func _zone_horizontal(weights: Array, row: int, a: int, b: int) -> String:
	var share_a: float = _leg_share(weights, row, a)
	var share_b: float = _leg_share(weights, row, b)
	if share_a >= 0.999 and share_b >= 0.999:
		return "panel"
	if share_a <= 0.001 and share_b <= 0.001:
		return "rigid"
	if (share_a >= 0.999) != (share_b >= 0.999):
		return "edge"
	return "ramp"


func _zone_vertical(weights: Array, row: int, column: int) -> String:
	if row == 0:
		return "band"
	var share_a: float = _leg_share(weights, row, column)
	var share_b: float = _leg_share(weights, row + 1, column)
	if share_a >= 0.999 and share_b >= 0.999:
		return "panel"
	if share_a <= 0.001 and share_b <= 0.001:
		return "rigid"
	return "ramp"


func _report_zones(label: String, stats: Dictionary) -> void:
	var zones: Dictionary = stats["zones"]
	if zones.is_empty():
		return
	var order: Array[String] = ["panel", "rigid", "band", "edge", "ramp"]
	for zone: String in order:
		if not zones.has(zone):
			continue
		var zone_stats: Dictionary = zones[zone]
		print("          %-6s stretch %.2fx   squeeze %.2fx" % [
			zone, float(zone_stats["stretch"]), float(zone_stats["squeeze"]),
		])
		if String(zone_stats["where"]) != "":
			print("                 pulled: %s" % String(zone_stats["where"]))
		if String(zone_stats["pinch"]) != "" and float(zone_stats["squeeze"]) < 0.90:
			print("                 pinched: %s" % String(zone_stats["pinch"]))


func _sleeves() -> Array:
	return [
		{"label": "b_only", "design": _design(1.09, 1.04, _skin_off())},
		{"label": "band_c44_pin45", "design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.72, 0.35, 0.045, "hips"))},
		{"label": "band_c52_pin45", "design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.62, 0.26, 0.045, "hips"))},
		{"label": "band_c60_pin45", "design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.50, 0.17, 0.045, "hips"))},
		{"label": "band_c44_pin90", "design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.72, 0.35, 0.090, "hips"))},
		{"label": "band_c44_pin140", "design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.72, 0.35, 0.140, "hips"))},
		{"label": "band_c44_pin250", "design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.72, 0.35, 0.250, "hips"))},
		{"label": "legs_c44_pin90", "design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.72, 0.35, 0.090, "legs"))},
		{"label": "ring_c44_pin45", "design": _design(1.09, 1.04, _swing(0.020, -0.050, 0.72, 0.35, 0.045, "hips"))},
	]


## A rigid swing panel: full weight inside `core` (a cosine), ramping out to zero at
## `edge`, with a one-row height transition and a `pin` half-width of Hips weight at the
## centre line (or the two legs sharing it when `centre` is "legs").
func _swing(
	row_top: float, row_bottom: float, core: float, edge: float, pin: float, centre: String
) -> Dictionary:
	return {
		"enabled": true,
		"mode": "swing",
		"back_max": 0.0,
		"front_max": 1.0,
		"front_start": edge,
		"front_full": core,
		"height_start": row_top,
		"height_full": row_bottom,
		"side_ramp": pin,
		"centre": centre,
	}
