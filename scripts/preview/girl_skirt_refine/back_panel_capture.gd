extends "res://scripts/preview/girl_skirt_refine/coverage_capture.gd"
## READ-ONLY Stage 1 / Stage 2 prototype harness for the approved Option 3 skirt.
##
## Measures, on the REAL animated Girl avatar, the leg-to-skirt penetration of:
##   current   the shipped production skirt (unchanged)                       reference
##   b_only    Candidate B widths, no skinning                       (audit only)
##   back_b    Candidate B + back-panel leg skinning                  the approved plan
##   full_b    Candidate B + back AND front skinning                  diagnostic
##   full_b70  as full_b but a stronger weight                        diagnostic
##
## Everything about the geometry comes from the shared preview builder, and the fabric
## surface used for measurement is `deformed_rows()` - the SAME weight field the rendered
## mesh is skinned with - so the numbers describe the fabric on screen, not a rest-pose
## approximation. `GridSurface` mimics the analytic evaluator's `radius_at` interface, so
## the inherited penetration accumulation, band and sector breakdown are reused verbatim
## for both the static and the skinned skirt.
##
## Run windowed (a blank frame rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_refine/BackPanelCapture.tscn

const V3_SCRIPT: GDScript = preload("res://scripts/preview/girl_skirt_refine/skirt_variant_v3.gd")
const OUT_DIR_BP: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_back_panel"
## A quad edge may not stretch past this multiple of its rest length, nor compress below
## the reciprocal, or the pleats would be visibly torn.
const MAX_STRETCH: float = 2.20
const MIN_SQUEEZE: float = 0.45
## The pink navy shorts reach this far below the Hips bone; the hem must not lift above it.
const SHORTS_LOWEST: float = -0.1674

var _builder: Node3D = null


## Fabric surface read off the DEFORMED vertex grid: `radius_at(height, angle)` behaves
## exactly like the analytic evaluator, so every inherited measurement path works on it.
class GridSurface extends Node3D:
	## Fabric rows 0..HEM_ROW make up the pleated body; the rolled edge below is ignored,
	## the same span the analytic evaluator uses.
	const HEM_ROW: int = 7

	var rows: Array = []

	## Rebuilds the angle-sorted lookup for one posed grid.
	func prepare(grid: Array) -> void:
		rows.clear()
		for row_index: int in grid.size():
			var source: Array = grid[row_index]
			var entries: Array = []
			var total: float = 0.0
			for vertex: Vector3 in source:
				var angle: float = wrapf(atan2(vertex.x, vertex.z), 0.0, TAU)
				entries.append(Vector3(
					angle, sqrt(vertex.x * vertex.x + vertex.z * vertex.z), vertex.y
				))
				total += vertex.y
			entries.sort_custom(
				func(a: Vector3, b: Vector3) -> bool: return a.x < b.x
			)
			if not entries.is_empty():
				# Duplicate the first column one turn later so the seam interpolates.
				var first: Vector3 = entries[0]
				entries.append(Vector3(first.x + TAU, first.y, first.z))
			rows.append({
				"entries": entries,
				"mean": total / float(maxi(source.size(), 1)),
			})

	func radius_at(height: float, angle: float) -> float:
		if rows.size() <= HEM_ROW:
			return 0.0
		if height >= float((rows[0] as Dictionary)["mean"]):
			return _sample(0, angle).y
		if height <= float((rows[HEM_ROW] as Dictionary)["mean"]):
			return _sample(HEM_ROW, angle).y
		for index: int in HEM_ROW:
			var upper: Dictionary = rows[index]
			var lower: Dictionary = rows[index + 1]
			if height <= float(upper["mean"]) and height >= float(lower["mean"]):
				var a: Vector2 = _sample(index, angle)
				var b: Vector2 = _sample(index + 1, angle)
				var drop: float = a.x - b.x
				var t: float = 0.0 if absf(drop) < 0.000001 else (a.x - height) / drop
				return lerpf(a.y, b.y, clampf(t, 0.0, 1.0))
		return _sample(HEM_ROW, angle).y

	## (height, radius) of one grid row at an arbitrary angle.
	func _sample(index: int, angle: float) -> Vector2:
		var entries: Array = (rows[index] as Dictionary)["entries"]
		if entries.size() < 2:
			return Vector2.ZERO
		var target: float = wrapf(angle, 0.0, TAU)
		var previous: Vector3 = entries[0]
		for slot: int in range(1, entries.size()):
			var current: Vector3 = entries[slot]
			if current.x >= target:
				var span: float = current.x - previous.x
				var t: float = 0.0 if span <= 0.000001 else (target - previous.x) / span
				return Vector2(
					lerpf(previous.z, current.z, t), lerpf(previous.y, current.y, t)
				)
			previous = current
		return Vector2(previous.z, previous.y)


func _ready() -> void:
	_save = TestSaveGuard.new("girl_skirt_back_panel")
	DirAccess.make_dir_recursive_absolute(OUT_DIR_BP)
	print("skirt_back_panel: writing to %s" % OUT_DIR_BP)
	await get_tree().process_frame
	await _run_stages()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SKIRT BACK PANEL RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SKIRT BACK PANEL RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run_stages() -> void:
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
	# Freeze the clips: every pose below is an explicit `seek`, and a clip that keeps
	# advancing between the seek and the sample makes two runs disagree by a few
	# millimetres. Frozen, the measurement and the captures are exactly reproducible.
	_anim.speed_scale = 0.0
	print("   info clips: %s" % str(_anim.get_animation_list()))

	# --- production reference -----------------------------------------------------
	var production: Dictionary = await _measure_all_poses("production", _production_mirror())
	print("")
	print("== reference: shipped production skirt (unchanged) ==")
	await _capture_comparison("current")

	# --- subjects ----------------------------------------------------------------
	# `gate` subjects must pass every acceptance check; the others are evidence of what the
	# rejected mechanism does, so their measured failures are reported, not enforced.
	var stages: Array = [
		{
			"label": "b_only",
			"title": "PROPOSAL: Candidate B widths, rigid (Stage 2 without Stage 1)",
			"design": _design(1.09, 1.04, _skin_off()),
			"gate": true,
			"shots": true,
		},
		{
			"label": "back_b",
			"title": "EVIDENCE: Candidate B + back-panel leg skinning 0.55 (approved Stage 1)",
			"design": _design(1.09, 1.04, _skin(0.55, 0.0)),
			"gate": false,
			"shots": true,
		},
		{
			"label": "full_b",
			"title": "EVIDENCE: Candidate B + back and front skinning 0.55",
			"design": _design(1.09, 1.04, _skin(0.55, 0.55)),
			"gate": false,
			"shots": true,
		},
		{
			"label": "full_b70",
			"title": "EVIDENCE: Candidate B + back 0.62 / front 0.70 skinning",
			"design": _design(1.09, 1.04, _skin(0.62, 0.70)),
			"gate": false,
			"shots": false,
		},
	]
	var summaries: Dictionary = {"production": production}
	var deformations: Dictionary = {}
	for stage: Dictionary in stages:
		var label: String = String(stage["label"])
		var summary: Dictionary = await _split(String(stage["title"]), label, stage["design"])
		if summary.is_empty():
			continue
		summaries[label] = summary
		var weights_ok: bool = _audit_weights(label)
		if bool(stage["gate"]):
			_check(weights_ok, "%s: every vertex weight sums to exactly 1 (hips >= 0)" % label)
			_validate_grid_surface(label, _builder)
		deformations[label] = await _deformation_audit(label, _builder, bool(stage["gate"]))
		if bool(stage["shots"]):
			await _capture_comparison(label)
		print("")
		_compare_sectors(label, production, summary)

	print("")
	print("== summary: through-cloth leg points (lower is better) ==")
	print("   subject      total  front   side   back    worst   stretch  squeeze   hem low")
	for key: String in summaries:
		var stats: Dictionary = summaries[key]
		var poses: Dictionary = stats["poses"]
		var total: int = 0
		var front: int = 0
		var back: int = 0
		var side: int = 0
		for pose: String in poses:
			total += int((poses[pose] as Dictionary)["count"])
			front += int((poses[pose] as Dictionary)["count_front"])
			side += int((poses[pose] as Dictionary)["count_side"])
			back += int((poses[pose] as Dictionary)["count_back"])
		var deformation: Dictionary = deformations.get(
			key, {"stretch": 0.0, "squeeze": 1.0, "hem_low": 0.0}
		)
		print("   %-11s %5d  %5d  %5d  %5d  %6.1f   %5.2fx   %5.2fx   %+.4f" % [
			key, total, front, side, back, float(stats["worst"]) * 1000.0,
			float(deformation["stretch"]), float(deformation["squeeze"]),
			float(deformation["hem_low"]),
		])


## Installs one design, measures every pose against its own deformed surface, and returns
## the summary so the candidates can be compared without re-running.
func _split(title: String, label: String, design: Dictionary) -> Dictionary:
	var node: Node3D = await _install_v3(design, label)
	if node == null:
		return {}
	_builder = node
	print("")
	print("== %s ==" % title)
	_report_width(label, node)
	_check(
		float(node.call("max_leg_weight")) <= 1.0,
		"%s: peak leg weight %.2f leaves the hips holding the rest" % [
			label, float(node.call("max_leg_weight")),
		]
	)
	var surface: GridSurface = GridSurface.new()
	var summary: Dictionary = await _measure_all_poses(label, surface)
	return summary


func _production_mirror() -> Node3D:
	var mirror: Node3D = VARIANT_SCRIPT.new() as Node3D
	mirror.call("configure", _production_design())
	return mirror


# --- designs --------------------------------------------------------------------------

## Candidate B: peak radius +9 % from the hip ring down, +4 % on the upper ring, waist and
## band untouched. Same call the previous investigation used, so B is identical here.
func _design(factor: float, upper: float, skin: Dictionary) -> Dictionary:
	var side_flare: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var design: Dictionary = _widened_design(factor, side_flare, upper)
	design["skin"] = skin
	return design


func _skin_off() -> Dictionary:
	return {"enabled": false}


## The approved field. `back` and `front` are peak shares of the UpLeg rotation; the front
## is 0.0 for the approved Stage 1 prototype and only varies in the diagnostics.
func _skin(back: float, front: float) -> Dictionary:
	return {
		"enabled": true,
		"back_max": back,
		"back_start": 0.10,
		"back_full": 0.82,
		"front_max": front,
		"front_start": 0.12,
		"front_full": 0.80,
		"height_start": 0.005,
		"height_full": -0.075,
		"side_ramp": 0.10,
	}


# --- installation ----------------------------------------------------------------------

func _install_v3(design: Dictionary, label: String) -> Node3D:
	var current: Node3D = _find_named(_girl, "Skirt") as Node3D
	if current == null:
		_fail("%s: no Skirt node to replace" % label)
		return null
	_attachment = current.get_parent()
	# The skinned mesh lives under the Skeleton3D, not under the skirt node, so it has to
	# be cleared explicitly or the poses would stack two skirts.
	var stale: Array[Node] = []
	for child: Node in _skeleton.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("SkirtMesh"):
			stale.append(child)
	for node_to_free: Node in stale:
		_skeleton.remove_child(node_to_free)
		node_to_free.free()
	_attachment.remove_child(current)
	current.free()
	var node: Node3D = V3_SCRIPT.new() as Node3D
	node.name = "Skirt"
	node.call("configure", design)
	_attachment.add_child(node)
	await get_tree().process_frame
	await get_tree().process_frame
	_skirt = node
	if node.call("mesh_instance") == null:
		_fail("%s: prototype built no mesh" % label)
		return null
	return node


# --- validation ------------------------------------------------------------------------

## The deformed-surface lookup must agree with the analytic rest surface when no weight is
## applied, otherwise every skinned number below would be measuring the lookup, not the skirt.
func _validate_grid_surface(label: String, builder: Node3D) -> void:
	var surface: GridSurface = GridSurface.new()
	surface.prepare(builder.call("deformed_rows"))
	# The builder's own analytic evaluator (inherited from v2) is the reference surface.
	var evaluator: Node3D = builder
	var worst: float = 0.0
	for height: float in [-0.050, -0.095, -0.135, -0.165]:
		for step: int in 72:
			var angle: float = TAU * float(step) / 72.0
			var measured: float = surface.radius_at(height, angle)
			var analytic: float = float(evaluator.call("radius_at", height, angle))
			worst = maxf(worst, absf(measured - analytic))
	_check(
		worst <= 0.0080,
		"%s: deformed-surface lookup matches the analytic surface (max err %.4f m)" % [
			label, worst,
		]
	)
	surface.free()


## Every vertex must sum to exactly 1, with no negative hips share: the mesh then cannot
## collapse, float or detach at any pose.
func _audit_weights(label: String) -> bool:
	var rows: Array = _builder.call("weight_rows")
	if rows.is_empty():
		_fail("%s: no weight grid" % label)
		return false
	var worst_sum: float = 0.0
	var worst_low: float = 1.0
	for row: Array in rows:
		for triplet: Vector3 in row:
			var total: float = triplet.x + triplet.y + triplet.z
			worst_sum = maxf(worst_sum, absf(total - 1.0))
			worst_low = minf(worst_low, minf(triplet.x, minf(triplet.y, triplet.z)))
	return worst_sum <= 0.0001 and worst_low >= -0.0001


## Deformation integrity across every pose: no NaN, bounded edge stretch, and a hem that
## stays at or below the shorts line. With `gate` false the findings are reported but not
## enforced, because that subject is a rejected experiment rather than a proposal.
func _deformation_audit(label: String, builder: Node3D, gate: bool) -> Dictionary:
	var worst_stretch: float = 0.0
	var worst_squeeze: float = 1.0
	var worst_pose: String = ""
	var broken: int = 0
	# Worst case is the pose whose LOWEST hem point sits highest, because that is where
	# the navy shorts underneath would start to show.
	var worst_hem: float = -1.0
	for pose: Dictionary in POSES:
		var clip: String = _pick_clip(_anim, pose["clips"])
		if clip == "":
			continue
		_anim.play(clip)
		_anim.seek(_anim.get_animation(clip).length * float(pose["fraction"]), true)
		await _frames(2)
		var rest: Array = builder.call("rest_rows")
		var now: Array = builder.call("deformed_rows")
		var pose_low: float = 0.0
		for row_index: int in now.size():
			for column: int in (now[row_index] as Array).size():
				var point: Vector3 = now[row_index][column]
				if not point.is_finite():
					broken += 1
					continue
				pose_low = minf(pose_low, point.y)
				var next: int = (column + 1) % (now[row_index] as Array).size()
				var around: float = _edge_ratio(rest, now, row_index, column, row_index, next)
				if around > worst_stretch:
					worst_stretch = around
					worst_pose = String(pose["label"])
				worst_squeeze = minf(worst_squeeze, around)
				if row_index + 1 < now.size():
					var down: float = _edge_ratio(rest, now, row_index, column, row_index + 1, column)
					if down > worst_stretch:
						worst_stretch = down
						worst_pose = String(pose["label"])
					worst_squeeze = minf(worst_squeeze, down)
		worst_hem = maxf(worst_hem, pose_low)
	print("        deformation: max stretch %.2fx (%s) / max squeeze %.2fx   lowest hem %+.4f m   (shorts %.4f m)" % [
		worst_stretch, worst_pose, worst_squeeze, worst_hem, SHORTS_LOWEST,
	])
	var intact: bool = worst_stretch <= MAX_STRETCH and worst_squeeze >= MIN_SQUEEZE
	if gate:
		_check(broken == 0, "%s: no NaN vertices in any pose" % label)
		_check(
			intact,
			"%s: pleats stay intact (stretch %.2fx / squeeze %.2fx within %.2f..%.2f)" % [
				label, worst_stretch, worst_squeeze, MIN_SQUEEZE, MAX_STRETCH,
			]
		)
		_check(
			worst_hem <= SHORTS_LOWEST,
			"%s: hem still covers the shorts at %.4f m" % [label, worst_hem]
		)
	else:
		print("        finding: %s %s the pleat limit and %s the shorts line" % [
			label,
			"meets" if intact else "BREAKS",
			"meets" if worst_hem <= SHORTS_LOWEST else "BREAKS",
		])
	return {
		"stretch": worst_stretch,
		"squeeze": worst_squeeze,
		"hem_low": worst_hem,
		"broken": broken,
		"intact": intact,
	}


func _edge_ratio(rest: Array, now: Array, row_a: int, col_a: int, row_b: int, col_b: int) -> float:
	var rest_a: Vector3 = rest[row_a][col_a]
	var rest_b: Vector3 = rest[row_b][col_b]
	var now_a: Vector3 = now[row_a][col_a]
	var now_b: Vector3 = now[row_b][col_b]
	var rest_length: float = rest_a.distance_to(rest_b)
	if rest_length < 0.0008:
		return 1.0
	return now_a.distance_to(now_b) / rest_length


func _compare_sectors(label: String, before: Dictionary, after: Dictionary) -> void:
	var before_poses: Dictionary = before["poses"]
	var after_poses: Dictionary = after["poses"]
	var totals: Dictionary = {"count": 0, "count_front": 0, "count_side": 0, "count_back": 0}
	var after_totals: Dictionary = {"count": 0, "count_front": 0, "count_side": 0, "count_back": 0}
	for pose: String in before_poses:
		for key: String in totals:
			totals[key] = int(totals[key]) + int((before_poses[pose] as Dictionary).get(key, 0))
	for pose: String in after_poses:
		for key: String in after_totals:
			after_totals[key] = int(after_totals[key]) + int((after_poses[pose] as Dictionary).get(key, 0))
	print("        vs production: total %d -> %d (%+.0f %%)   front %d -> %d   side %d -> %d   back %d -> %d   worst %.1f -> %.1f mm" % [
		int(totals["count"]), int(after_totals["count"]),
		100.0 * float(int(after_totals["count"]) - int(totals["count"])) / float(maxi(int(totals["count"]), 1)),
		int(totals["count_front"]), int(after_totals["count_front"]),
		int(totals["count_side"]), int(after_totals["count_side"]),
		int(totals["count_back"]), int(after_totals["count_back"]),
		float(before["worst"]) * 1000.0, float(after["worst"]) * 1000.0,
	])


# --- capture set: front, quarter, side, back in idle, walk, run and jump ---------------

func _capture_comparison(prefix: String) -> void:
	_play(_anim, ["Idle_A", "Idle", "Idle_B"], 0.40)
	await _frames(4)
	await _shot(_girl, prefix + "_idle_front", 0.55, 1.8, "front")
	await _shot(_girl, prefix + "_idle_quarter", 0.55, 1.8, "quarter")
	await _shot(_girl, prefix + "_idle_side", 0.55, 1.8, "side")
	await _shot(_girl, prefix + "_idle_back", 0.55, 1.8, "back")

	_play(_anim, ["Walk", "Walk_A", "Walking_A"], 0.30)
	await _frames(3)
	await _shot(_girl, prefix + "_walk_front", 0.50, 1.8, "front")
	await _shot(_girl, prefix + "_walk_quarter", 0.50, 1.8, "quarter")
	await _shot(_girl, prefix + "_walk_side", 0.50, 1.8, "side")
	await _shot(_girl, prefix + "_walk_back", 0.50, 1.8, "back")

	_play(_anim, ["Run", "Running_A", "Jog"], 0.30)
	await _frames(3)
	await _shot(_girl, prefix + "_run_front", 0.50, 1.8, "front")
	await _shot(_girl, prefix + "_run_quarter", 0.50, 1.8, "quarter")
	await _shot(_girl, prefix + "_run_side", 0.50, 1.8, "side")
	await _shot(_girl, prefix + "_run_back", 0.50, 1.8, "back")

	_play(_anim, ["Jump_Full_Short", "Jump"], 0.5)
	await _frames(3)
	await _shot(_girl, prefix + "_jump_front", 0.55, 1.8, "front")
	await _shot(_girl, prefix + "_jump_quarter", 0.55, 1.8, "quarter")
	await _shot(_girl, prefix + "_jump_side", 0.55, 1.8, "side")
	await _shot(_girl, prefix + "_jump_back", 0.55, 1.8, "back")


## The inherited measurement rebuilds the fabric surface before every pose, so a skinned
## subject is measured against the fabric exactly as the frame is rendered.
func _penetration(points: PackedVector3Array, evaluator: Node3D) -> Dictionary:
	if evaluator is GridSurface and _builder != null:
		(evaluator as GridSurface).prepare(_builder.call("deformed_rows"))
	return super._penetration(points, evaluator)


## Frames go to this run's own folder; the inherited `_shot` camera work is reused as is.
func _write(shot_name: String) -> void:
	for settle: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	var path: String = "%s/%s.png" % [OUT_DIR_BP, shot_name]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_written += 1
	var spread: int = _pixel_spread(image)
	if spread < 8:
		_fail("'%s' looks blank (spread %d)" % [shot_name, spread])
	else:
		print("   ok   wrote %s" % shot_name)
