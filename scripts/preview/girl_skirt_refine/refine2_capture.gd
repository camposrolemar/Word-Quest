extends Node3D
## READ-ONLY refinement comparison for the production knife-pleat school skirt.
##
## Nothing is written to production. The production skirt is used exactly as shipped for
## the "before" set; the "after" candidates are preview-only nodes swapped onto the same
## Hips BoneAttachment3D at runtime (the same non-production pattern the phase-1 harness
## used). Each candidate keeps the approved 10 knife pleats, the six profile rings, the
## valley radii, the skirt length and the width, so C3 coverage cannot regress:
##
##   pleats      10 knife pleats, same broad panels and narrow folds
##   rings       same heights / peak radii / depths as `girl_skirt.gd`
##   coverage    every valley is at or outside the production valley at that height, and
##               the lowest fabric is at least as low as the production hem (-0.1741 m)
##   material    same navy, same roughness, vertex colours as multipliers only
##
## What changes in the candidates:
##   * 8 fold samples instead of 5, so the depth turns over more facets (soft shoulders)
##   * a per-pleat depth wave (never deeper than the approved value)
##   * a smooth hem curve instead of the 0 / 0.03 / 0.06 / 0.45 / 0.95 staircase
##   * a pleated waistband at the fabric tint, with the top closed by the pleated row
##   * optional per-ring sway, so the crease lines are not parallel
##
## Output: front / quarter / side / back, waist close-ups, hem close-ups (front and right),
## Walk, Run, Jump and jump hem zooms, plus two waist shots with the skirt hidden so the
## source of the visible strip at the blouse line can be identified.
##
## Run windowed (the blank-frame check rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_refine/Refine2Capture.tscn

const VARIANT_SCRIPT: GDScript = preload("res://scripts/preview/girl_skirt_refine/skirt_variant_v2.gd")
const PRODUCTION_SKIRT: PackedScene = preload("res://scenes/gameplay/player/GirlSkirt.tscn")

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_refine2"
const SETTLE: int = 24
const BONE_SCALE: float = 45.0

## Production (Design B) reference geometry, read from `girl_skirt.gd`.
const PROD_LOWEST: float = -0.1741
const PROD_WIDTH: float = 0.4404
const PROD_WAIST_SWING: float = 0.0015
const PROD_HEM_SWING: float = 0.0171
const RING_HEIGHTS: Array[float] = [0.110, 0.020, -0.050, -0.095, -0.135, -0.165]
## Production valley radii at those heights (peak - 2 * depth).
const PROD_VALLEYS: Array[float] = [0.1154, 0.1545, 0.1860, 0.1915, 0.1964, 0.2000]
## How far below a ring its fold columns can hang.
const VALLEY_WINDOW: float = 0.0038
const MAX_HEM_STEP: float = 0.0010

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null
var _camera: Camera3D = null


func _ready() -> void:
	_save = TestSaveGuard.new("girl_skirt_refine2")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("skirt_refine2: writing to %s" % OUT_DIR)
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SKIRT REFINE2 RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SKIRT REFINE2 RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()
	_camera = _add_camera(34.0)
	_camera.current = true

	var girl: Player3D = _make_avatar("girl", "Girl", 0.0)
	add_child(girl)
	await _frames(SETTLE)
	var skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	if skirt == null:
		_fail("production GirlSkirt missing - no baseline to compare")
		return
	var attachment: Node = skirt.get_parent()

	var anim: AnimationPlayer = _find_anim(girl)
	if anim == null:
		_fail("girl avatar has no AnimationPlayer")
		return
	print("   info clips: %s" % str(anim.get_animation_list()))

	# --- before: the shipped skirt ------------------------------------------------
	print("")
	print("== before: production GirlSkirt (Design B) ==")
	_report_mesh("before", skirt)
	await _capture_set("before", girl, anim)

	# --- what is actually visible at the blouse line? -----------------------------
	_hide_skirt(girl)
	await _frames(4)
	await _shot(girl, "hidden_waist_back", 0.60, 0.85, "back")
	await _shot(girl, "hidden_waist_quarter", 0.60, 0.85, "quarter")
	_attach_production(attachment)
	await _frames(6)

	# --- after: candidates -------------------------------------------------------
	for design: Dictionary in _designs():
		var variant: Node3D = await _install(girl, design)
		if variant == null:
			continue
		print("")
		print("== after: %s ==" % str(design["nickname"]))
		_report_mesh(String(design["label"]), variant)
		_check_variant_mesh(design, variant)
		await _frames(4)
		await _capture_set(String(design["label"]), girl, anim)
		await _frames(2)


func _check_variant_mesh(design: Dictionary, variant: Node3D) -> void:
	var instance: MeshInstance3D = null
	if variant.get_child_count() > 0 and variant.get_child(0) is MeshInstance3D:
		instance = variant.get_child(0) as MeshInstance3D
	if instance == null or instance.mesh == null:
		_fail("%s produced no MeshInstance3D" % str(design["label"]))
		return
	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	_check(vertices.size() > 1000, "%s mesh built (%d verts)" % [str(design["label"]), vertices.size()])


# --- designs -------------------------------------------------------------------------

func _designs() -> Array:
	# Fold samples: seven of the eight columns sit on the fold side so the depth turn is
	# spread over five facets instead of the production two.
	#
	# Hem drop is a smooth periodic curve - full depth at the pleat crease (f = 0 = 1),
	# minimum at the middle of the panel (f = 0.5) - so the hemline is a continuous wave
	# with no step at the pleat seam. Production instead ramps the drop up with the pleat
	# inset and snaps back to zero at the seam, which is what produced the sawtooth.
	var columns: Array = [
		{"f": 0.00, "inset": 0.00, "dip": 1.000},
		{"f": 0.18, "inset": 0.02, "dip": 0.713},
		{"f": 0.36, "inset": 0.04, "dip": 0.182},
		{"f": 0.52, "inset": 0.07, "dip": 0.004},
		{"f": 0.66, "inset": 0.20, "dip": 0.232},
		{"f": 0.78, "inset": 0.45, "dip": 0.594},
		{"f": 0.88, "inset": 0.72, "dip": 0.865},
		{"f": 0.96, "inset": 0.95, "dip": 0.984},
	]
	var base_rings: Array = [
		{"h": 0.110, "peak": 0.1170, "depth": 0.0008},
		{"h": 0.020, "peak": 0.1635, "depth": 0.0045},
		{"h": -0.050, "peak": 0.1964, "depth": 0.0052},
		{"h": -0.095, "peak": 0.2045, "depth": 0.0065},
		{"h": -0.135, "peak": 0.2114, "depth": 0.0075},
		{"h": -0.165, "peak": 0.2180, "depth": 0.0090},
	]
	var sway: Array[float] = [0.020, 0.016, 0.008, 0.0, -0.008, -0.014]
	var still: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

	return [
		{
			"label": "after_soft",
			"nickname": "after A - soft folds, smooth hem, pleated waistband (no sway)",
			"scale": 45.0,
			"pleats": 10,
			"columns": columns,
			"rings": _rings_with_shift(base_rings, still),
			"dip_metres": 0.0035,
			"depth_wave": {"amp": 0.10, "lobes": 3, "phase": 0.8},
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
		},
		{
			"label": "after_sway",
			"nickname": "after B - soft folds + gentle crease sway",
			"scale": 45.0,
			"pleats": 10,
			"columns": columns,
			"rings": _rings_with_shift(base_rings, sway),
			"dip_metres": 0.0035,
			"depth_wave": {"amp": 0.14, "lobes": 3, "phase": 1.6},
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
		},
	]


func _rings_with_shift(base: Array, shifts: Array[float]) -> Array:
	var out: Array = []
	for index: int in base.size():
		var ring: Dictionary = base[index]
		out.append({
			"h": float(ring["h"]),
			"peak": float(ring["peak"]),
			"depth": float(ring["depth"]),
			"shift": shifts[index],
		})
	return out


# --- mesh diagnostics ----------------------------------------------------------------

## Reads the mesh back in world metres and reports the three things under investigation:
## the hem edge curve, the waist rows (proud band / open annulus / colour strip) and the
## pleat swing, then checks that coverage, length and width are still the approved ones.
func _report_mesh(label: String, skirt: Node3D) -> void:
	var instance: MeshInstance3D = null
	if skirt.get_child_count() > 0 and skirt.get_child(0) is MeshInstance3D:
		instance = skirt.get_child(0) as MeshInstance3D
	if instance == null or instance.mesh == null:
		_fail("%s has no mesh to inspect" % label)
		return
	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if vertices.is_empty():
		_fail("%s mesh has no vertices" % label)
		return

	var lowest: float = INF
	var highest: float = -INF
	var widest: float = 0.0
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		lowest = minf(lowest, y)
		highest = maxf(highest, y)
		widest = maxf(widest, _radius_of(vertex))

	print("   info %s: height %.3f m, width %.4f m, top %+.4f, bottom %+.4f" % [
		label, highest - lowest, widest * 2.0, highest, lowest,
	])
	print("        waist rows (h: min/max radius): %s" % _top_rows(vertices))
	print("        hem edge per column (mm below the pleat peak): %s" % _hem_profile(vertices))
	print("        hem adjacent steps: %s" % _hem_steps(vertices))
	print("        rings (peak/valley/depth): %s" % _ring_report(vertices))

	# The waist row is the one height where production stacks its proud 32-segment
	# waistband on top of the fabric, so only its valley is meaningful there.
	var waist_valley: float = _valley_radius_at(vertices, RING_HEIGHTS[0])
	var swings: Array = []
	var worst_valley: float = waist_valley - PROD_VALLEYS[0]
	for index: int in range(1, RING_HEIGHTS.size()):
		var peak: float = _peak_radius_at(vertices, RING_HEIGHTS[index])
		var valley: float = _valley_radius_at(vertices, RING_HEIGHTS[index])
		if peak <= 0.0 or valley == INF:
			_fail("%s ring %+.3f could not be measured" % [label, RING_HEIGHTS[index]])
			return
		swings.append(peak - valley)
		worst_valley = minf(worst_valley, valley - PROD_VALLEYS[index])
	print("        pleat swing by ring (waist excluded): %s" % str(swings))

	_check(lowest <= PROD_LOWEST + 0.0005, "%s keeps the production hem depth (%+.4f m)" % [label, lowest])
	_check(widest * 2.0 <= PROD_WIDTH + 0.0005, "%s keeps the production width (%.4f m)" % [label, widest * 2.0])
	_check(
		worst_valley >= -0.0001,
		"%s valleys stay at or outside the production valleys (worst %+.4f m)" % [label, worst_valley]
	)


## Radius range of the topmost rows, which is where the proud waistband and the open
## annulus show up: production has a 32-segment circle at r 0.1200 above a 50-column
## pleat row at r 0.1170, and a cap that starts 3 mm inboard of it.
func _top_rows(vertices: PackedVector3Array) -> String:
	var heights: Dictionary = {}
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		if y < 0.095:
			continue
		var key: int = int(round(y * 10000.0))
		if not heights.has(key):
			heights[key] = [INF, 0.0]
		var band: Array = heights[key]
		band[0] = minf(float(band[0]), _radius_of(vertex))
		band[1] = maxf(float(band[1]), _radius_of(vertex))
	var keys: Array = heights.keys()
	keys.sort()
	keys.reverse()
	var parts: PackedStringArray = PackedStringArray()
	for key: int in keys:
		var band: Array = heights[key]
		parts.append("%+.4f: %.4f/%.4f" % [float(key) / 10000.0, float(band[0]), float(band[1])])
	return ", ".join(parts)


## The hem edge as one pleat of samples: how far each column hangs below the pleat's
## highest hem vertex. A staircase here is what reads as a jagged hemline.
func _hem_profile(vertices: PackedVector3Array) -> String:
	var columns: Dictionary = {}
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		if y > -0.1635:
			continue
		var key: int = _angle_key(vertex)
		columns[key] = minf(float(columns.get(key, INF)), y)
	if columns.is_empty():
		return "none"
	var angles: Array = columns.keys()
	angles.sort()
	var lowest: float = INF
	for angle: int in angles:
		lowest = minf(lowest, float(columns[angle]))
	var parts: PackedStringArray = PackedStringArray()
	for index: int in mini(angles.size(), 8):
		parts.append("%.2f" % ((float(columns[angles[index]]) - lowest) * 1000.0))
	return ", ".join(parts)


## Largest jump between neighbouring hem columns, and how many jumps exceed 1 mm.
func _hem_steps(vertices: PackedVector3Array) -> String:
	var columns: Dictionary = {}
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		if y > -0.1635:
			continue
		var key: int = _angle_key(vertex)
		columns[key] = minf(float(columns.get(key, INF)), y)
	var angles: Array = columns.keys()
	angles.sort()
	var worst: float = 0.0
	var coarse: int = 0
	for index: int in angles.size():
		var current: float = float(columns[angles[index]])
		var following: float = float(columns[angles[(index + 1) % angles.size()]])
		var step: float = absf(following - current)
		worst = maxf(worst, step)
		if step > 0.00075:
			coarse += 1
	return "worst %.2f mm, %d steps over 0.75 mm" % [worst * 1000.0, coarse]


func _ring_report(vertices: PackedVector3Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for index: int in RING_HEIGHTS.size():
		var height: float = RING_HEIGHTS[index]
		var valley: float = _valley_radius_at(vertices, height)
		if index == 0:
			parts.append("%+.3f:valley %.4f" % [height, valley])
			continue
		var peak: float = _peak_radius_at(vertices, height)
		parts.append("%+.3f:%.4f/%.4f/%.4f" % [height, peak, valley, peak - valley])
	return ", ".join(parts)


# --- capture set ---------------------------------------------------------------------

func _capture_set(prefix: String, girl: Player3D, anim: AnimationPlayer) -> void:
	_play(anim, ["Idle_A", "Idle", "Idle_B"], 0.4)
	await _frames(4)
	await _shot(girl, prefix + "_idle_front", 0.55, 1.8, "front")
	await _shot(girl, prefix + "_idle_quarter", 0.55, 1.8, "quarter")
	await _shot(girl, prefix + "_idle_side", 0.55, 1.8, "side")
	await _shot(girl, prefix + "_idle_back", 0.55, 1.8, "back")
	await _shot(girl, prefix + "_waist_back", 0.62, 0.80, "back")
	await _shot(girl, prefix + "_waist_quarter", 0.62, 0.80, "quarter")
	await _shot(girl, prefix + "_hem_front", 0.42, 1.1, "front")
	await _shot(girl, prefix + "_hem_right", 0.42, 1.1, "right")

	_play(anim, ["Walk", "Walking_A", "Walk_A"], 0.25)
	await _frames(3)
	await _shot(girl, prefix + "_walk_front", 0.50, 1.8, "front")
	await _shot(girl, prefix + "_walk_side", 0.50, 1.8, "side")

	_play(anim, ["Running_A", "Run", "Jog", "Walk"], 0.5)
	await _frames(3)
	await _shot(girl, prefix + "_run_quarter", 0.50, 1.8, "quarter")

	_play(anim, ["Jump_Full_Short", "Jump_Full_Long", "Jump_Start", "Jump"], 0.5)
	await _frames(3)
	await _shot(girl, prefix + "_jump_front", 0.55, 1.8, "front")
	await _shot(girl, prefix + "_jump_hem_front", 0.42, 1.1, "front")


func _shot(subject: Node3D, shot_name: String, focus_y: float, distance: float, view: String) -> void:
	var centre: Vector3 = subject.global_position + Vector3(0.0, focus_y, 0.0)
	var camera_pos: Vector3
	match view:
		"quarter":
			camera_pos = Vector3(centre.x + distance * 0.7, centre.y + 0.05, centre.z + distance * 0.7)
		"side":
			camera_pos = Vector3(centre.x + distance, centre.y + 0.05, centre.z)
		"right":
			camera_pos = Vector3(centre.x + distance * 0.85, centre.y - 0.05, centre.z + distance * 0.45)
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
		print("   ok   wrote %s (spread %d)" % [shot_name, spread])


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

func _install(girl: Player3D, design: Dictionary) -> Node3D:
	var current: Node3D = _find_named(girl, "Skirt") as Node3D
	if current == null:
		_fail("no Skirt node to replace on the avatar")
		return null
	var attachment: Node = current.get_parent()
	attachment.remove_child(current)
	current.free()
	var variant: Node3D = VARIANT_SCRIPT.new() as Node3D
	variant.name = "Skirt"
	variant.call("configure", design)
	attachment.add_child(variant)
	await get_tree().process_frame
	return variant


func _hide_skirt(girl: Player3D) -> void:
	var skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	if skirt == null:
		return
	var attachment: Node = skirt.get_parent()
	attachment.remove_child(skirt)
	skirt.free()


func _attach_production(attachment: Node) -> void:
	var skirt: Node3D = PRODUCTION_SKIRT.instantiate() as Node3D
	if skirt == null:
		_fail("GirlSkirt.tscn did not instantiate")
		return
	skirt.name = "Skirt"
	attachment.add_child(skirt)


# --- mesh helpers --------------------------------------------------------------------

func _radius_of(vertex: Vector3) -> float:
	return sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE


func _peak_radius_at(vertices: PackedVector3Array, height: float) -> float:
	var minima: Dictionary = _column_minima(vertices, height - 0.00005, height + 0.00005)
	var peak: float = 0.0
	for key: int in minima:
		peak = maxf(peak, float(minima[key]))
	return peak


func _valley_radius_at(vertices: PackedVector3Array, height: float) -> float:
	var minima: Dictionary = _column_minima(vertices, height - VALLEY_WINDOW, height + 0.00005)
	var valley: float = INF
	for key: int in minima:
		valley = minf(valley, float(minima[key]))
	return valley


func _column_minima(vertices: PackedVector3Array, low: float, high: float) -> Dictionary:
	var minima: Dictionary = {}
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		if y < low or y > high:
			continue
		var key: int = _angle_key(vertex)
		minima[key] = minf(float(minima.get(key, INF)), _radius_of(vertex))
	return minima


func _angle_key(vertex: Vector3) -> int:
	return int(round(wrapf(atan2(vertex.x, vertex.z), 0.0, TAU) * 4000.0))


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


# --- animation helpers -----------------------------------------------------------------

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


# --- generic helpers -------------------------------------------------------------------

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
