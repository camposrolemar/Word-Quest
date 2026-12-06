extends "res://scripts/preview/girl_skirt_refine/back_panel_capture.gd"
## READ-ONLY capture harness for the RIGID SWING FRONT PANEL experiment.
##
## Subjects, all on the REAL animated Girl avatar with the production clips:
##   current   the shipped production skirt                                  reference
##   b_only    Candidate B widths, no skinning                  the approved shape
##   swing     Candidate B + a FULL-weight (1.0) swing front panel
##   swing_soft  the same panel with a wide centre ramp, as the gentlest variant
##
## Every subject gets 16 shots (front / quarter / side / back in idle, walk, run, jump)
## plus three close-ups of the front panel transition and the hem, so the seam can be
## judged at the scale the player never sees as well as at the scale they do.
##
## The seam audit is the part that decides the verdict: it measures every fabric edge and
## separates the RIGID part of the skirt from the edges where a moving panel meets fabric
## that stays on the Hips. Those edges are where a swing panel can tear or pinch.
##
## Run windowed (a blank frame rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_refine/SwingPanelCapture.tscn

const OUT_DIR_SWING: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_swing_panel"
## A seam edge may not stretch past this multiple of its rest length, nor pinch below the
## reciprocal. A rigid panel should not touch these numbers at all: a seam is the only
## thing that can.
const SEAM_STRETCH: float = 2.20
const SEAM_SQUEEZE: float = 0.45
## Jump and run swing the thighs hardest, so the seam close-ups use those poses.
const CLOSEUP_POSES: Array = [
	{"label": "walk_30", "clips": ["Walk", "Walk_A", "Walking_A"], "fraction": 0.30},
	{"label": "run_30", "clips": ["Run", "Running_A", "Jog"], "fraction": 0.30},
]


func _ready() -> void:
	_save = TestSaveGuard.new("girl_skirt_swing_panel")
	DirAccess.make_dir_recursive_absolute(OUT_DIR_SWING)
	print("skirt_swing_panel: writing to %s" % OUT_DIR_SWING)
	await get_tree().process_frame
	await _run_stages()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SKIRT SWING PANEL RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SKIRT SWING PANEL RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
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
	# Frozen clips: every pose is an explicit `seek`, so the numbers and the images are
	# reproducible run to run (unfrozen they drifted by up to 10 %).
	_anim.speed_scale = 0.0

	var production: Dictionary = await _measure_all_poses("production", _production_mirror())
	print("")
	print("== reference: shipped production skirt (unchanged) ==")
	await _capture_comparison("current")
	await _closeups("current")

	var stages: Array = [
		{
			"label": "b_only",
			"title": "CONTROL: Candidate B widths, rigid (no skinning)",
			"design": _design(1.09, 1.04, _skin_off()),
			"gate": false,
			"rigid": true,
		},
		{
			"label": "swing",
			"title": "PROPOSAL: Candidate B + rigid swing front panel, full 1.0 weight",
			"design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.50, 0.17, 0.045, "hips")),
			"gate": true,
			"rigid": false,
		},
		{
			"label": "swing_soft",
			"title": "VARIANT: same panel with a wide centre ramp (gentlest seam)",
			"design": _design(1.09, 1.04, _swing(0.110, 0.020, 0.72, 0.35, 0.140, "hips")),
			"gate": false,
			"rigid": false,
		},
	]
	var summaries: Dictionary = {"production": production}
	var seams: Dictionary = {}
	for stage: Dictionary in stages:
		var label: String = String(stage["label"])
		var summary: Dictionary = await _split(String(stage["title"]), label, stage["design"])
		if summary.is_empty():
			continue
		summaries[label] = summary
		_check(_audit_weights(label), "%s: every vertex weight sums to exactly 1" % label)
		# The rest-surface lookup can only be validated where the fabric is NOT moving:
		# comparing a skinned surface against the rest formula is meant to disagree.
		if bool(stage["rigid"]):
			_validate_grid_surface(label, _builder)
		seams[label] = await _seam_audit(label, bool(stage["gate"]))
		await _capture_comparison(label)
		await _closeups(label)
		print("")
		_compare_sectors(label, production, summary)

	print("")
	print("== summary: through-cloth leg points (lower is better) ==        seam edges")
	print("   subject      total  front   side   back    worst   | seam stretch  seam squeeze")
	for key: String in summaries:
		var stats: Dictionary = summaries[key]
		var poses: Dictionary = stats["poses"]
		var total: int = 0
		var front: int = 0
		var side: int = 0
		var back: int = 0
		for pose: String in poses:
			total += int((poses[pose] as Dictionary)["count"])
			front += int((poses[pose] as Dictionary)["count_front"])
			side += int((poses[pose] as Dictionary)["count_side"])
			back += int((poses[pose] as Dictionary)["count_back"])
		var seam: Dictionary = seams.get(key, {"stretch": 0.0, "squeeze": 1.0})
		print("   %-11s %5d  %5d  %5d  %5d  %6.1f   |  %8.2fx  %10.2fx" % [
			key, total, front, side, back, float(stats["worst"]) * 1000.0,
			float(seam["stretch"]), float(seam["squeeze"]),
		])


## Seam audit: the worst edge deformation among edges that join moving fabric to fabric
## that stays on the Hips, and separately the rigid interior (which must stay at 1.00x,
## otherwise the panel is not actually rigid).
func _seam_audit(label: String, gate: bool) -> Dictionary:
	var worst_seam: float = 0.0
	var worst_seam_where: String = ""
	var worst_pinch: float = 1.0
	var worst_pinch_where: String = ""
	var rigid_worst: float = 0.0
	for pose: Dictionary in POSES:
		var clip: String = _pick_clip(_anim, pose["clips"])
		if clip == "":
			continue
		_anim.play(clip)
		_anim.seek(_anim.get_animation(clip).length * float(pose["fraction"]), true)
		await _frames(2)
		var rest: Array = _builder.call("rest_rows")
		var now: Array = _builder.call("deformed_rows")
		var weights: Array = _builder.call("weight_rows")
		if now.is_empty():
			continue
		for row_index: int in now.size():
			var row: Array = now[row_index]
			for column: int in row.size():
				var next: int = (column + 1) % row.size()
				var share_a: float = _share(weights, row_index, column)
				var share_b: float = _share(weights, row_index, next)
				var ratio: float = _edge_ratio(rest, now, row_index, column, row_index, next)
				var where: String = "%s h r%d c%d %.1f->%.1f mm" % [
					str(pose["label"]), row_index, column,
					_rest_mm(rest, now, row_index, column, row_index, next),
					_now_mm(now, row_index, column, row_index, next),
				]
				var fixed_a: bool = share_a >= 0.999 or share_a <= 0.001
				var fixed_b: bool = share_b >= 0.999 or share_b <= 0.001
				if fixed_a and fixed_b:
					rigid_worst = maxf(rigid_worst, ratio)
				if absf(share_a - share_b) > 0.05:
					# One endpoint swings, the other does not: this is a seam edge.
					if ratio > worst_seam:
						worst_seam = ratio
						worst_seam_where = where
					if ratio < worst_pinch:
						worst_pinch = ratio
						worst_pinch_where = where
				if row_index + 1 < now.size():
					var down_a: float = _share(weights, row_index, column)
					var down_b: float = _share(weights, row_index + 1, column)
					var down: float = _edge_ratio(rest, now, row_index, column, row_index + 1, column)
					var down_where: String = "%s v r%d c%d %.1f->%.1f mm" % [
						str(pose["label"]), row_index, column,
						_rest_mm(rest, now, row_index, column, row_index + 1, column),
						_now_mm(now, row_index, column, row_index + 1, column),
					]
					if absf(down_a - down_b) > 0.05:
						if down > worst_seam:
							worst_seam = down
							worst_seam_where = down_where
						if down < worst_pinch:
							worst_pinch = down
							worst_pinch_where = down_where
					elif down_a >= 0.999 and down_b >= 0.999:
						rigid_worst = maxf(rigid_worst, down)
	print("        seam: stretch %.2fx (%s)" % [worst_seam, worst_seam_where])
	print("        seam: squeeze %.2fx (%s)" % [worst_pinch, worst_pinch_where])
	print("        rigid interior: worst edge %.2fx" % rigid_worst)
	if gate:
		_check(
			worst_seam <= SEAM_STRETCH and worst_pinch >= SEAM_SQUEEZE,
			"%s: the panel seam stays whole (stretch %.2fx / squeeze %.2fx within %.2f..%.2f)" % [
				label, worst_seam, worst_pinch, SEAM_SQUEEZE, SEAM_STRETCH,
			]
		)
	return {
		"stretch": worst_seam, "squeeze": worst_pinch,
		"stretch_where": worst_seam_where, "squeeze_where": worst_pinch_where,
	}


func _share(weights: Array, row: int, column: int) -> float:
	var triplet: Vector3 = weights[row][column]
	return triplet.y + triplet.z


func _rest_mm(rest: Array, now: Array, row_a: int, col_a: int, row_b: int, col_b: int) -> float:
	return (rest[row_a][col_a] as Vector3).distance_to(rest[row_b][col_b]) * 1000.0


func _now_mm(now: Array, row_a: int, col_a: int, row_b: int, col_b: int) -> float:
	return (now[row_a][col_a] as Vector3).distance_to(now[row_b][col_b]) * 1000.0


## Close-ups of the front panel transition (waist band) and the hem, at the two poses that
## swing the thighs hardest. Same camera work as the inherited `_shot`, nearer and lower.
func _closeups(prefix: String) -> void:
	_play(_anim, ["Walk", "Walk_A", "Walking_A"], 0.30)
	await _frames(3)
	await _shot(_girl, prefix + "_cu_walk_transition", 0.598, 0.60, "front")
	await _shot(_girl, prefix + "_cu_walk_hem", 0.455, 0.55, "quarter")
	_play(_anim, ["Run", "Running_A", "Jog"], 0.30)
	await _frames(3)
	await _shot(_girl, prefix + "_cu_run_front", 0.520, 0.55, "front")
	await _shot(_girl, prefix + "_cu_run_hem", 0.440, 0.50, "front")


## The RIGID SWING weight field: `core`/`edge` bound the front sector (cosine), `row_top`
## to `row_bottom` is the one-row height transition, `pin` is the Hips half-width at the
## centre line, and `centre` says who owns that strip ("hips" or "legs").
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


## Frames go to this run's own folder.
func _write(shot_name: String) -> void:
	for settle: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	var path: String = "%s/%s.png" % [OUT_DIR_SWING, shot_name]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_written += 1
	var spread: int = _pixel_spread(image)
	if spread < 8:
		_fail("'%s' looks blank (spread %d)" % [shot_name, spread])
	else:
		print("   ok   wrote %s" % shot_name)
