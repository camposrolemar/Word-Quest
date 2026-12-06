extends Node3D
## READ-ONLY skirt refinement comparison - no production file is modified.
##
## Puts three candidate skirts on the REAL production Girl avatar (built through
## `VillageWorld.configure_avatar`, so profile -> CharacterProfiles.appearance() ->
## wear_skirt -> the Hips BoneAttachment3D path is the shipped one) and captures the same
## shot set for each, plus the current production `GirlSkirt` as the baseline:
##
##   <prefix>_idle_full_front   gameplay-verification framing (focus 0.88 / 3.2 m)
##   <prefix>_idle_front|quarter|side|back   skirt framing (0.55 / 1.8 m)
##   <prefix>_idle_hem_front|side            hem zoom (0.42 / 1.1 m)
##   <prefix>_walk_front|side                Walk at 25 % of the clip
##   <prefix>_run_front|quarter              Running at 50 % (falls back to Walk)
##   <prefix>_jump_front|side                Jump tuck at 50 %
##   <prefix>_jump_hem_front|side            jump hem zoom (navy-shorts coverage check)
##
## Every candidate keeps the production fit anchors (waist / pelvis / mid / hem radii
## measured on the real body) and only ever moves the pleat VALLEYS outward and downward,
## so coverage of the painted navy shorts can only improve on the C3 baseline that was
## already verified. Each design is checked against that baseline numerically.
##
## Save data is isolated through TestSaveGuard; nothing is written outside OUT_DIR.
##
## Run windowed (the blank-frame check rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_refine/RefineCapture.tscn

const VARIANT_SCRIPT: GDScript = preload("res://scripts/preview/girl_skirt_refine/skirt_variant.gd")
const MEASURE_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/skirt_fit_measure.gd")

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_refine"
const SETTLE: int = 24

## Lowest point of the approved C3 production skirt (hem -0.165 minus the 4 mm lip) and
## the lowest painted-navy texel of the body during the Jump tuck. A candidate must reach
## at least as low as C3 and always below the shorts.
const C3_HEM_BOTTOM: float = -0.1690
const SHORTS_TUCK_BOTTOM: float = -0.1674

## C3 production valley radii (peak-to-valley inner surface) by height, from girl_skirt.gd.
const C3_VALLEYS: Array = [
	Vector2(0.110, 0.114),
	Vector2(-0.050, 0.186),
	Vector2(-0.105, 0.184),
	Vector2(-0.165, 0.164),
]

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null
var _camera: Camera3D = null
## Measured knee height, reported so the hem length is read against the real rig.
var _last_knee_h: float = -0.208


func _ready() -> void:
	_save = TestSaveGuard.new("girl_skirt_refine")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("skirt_refine: writing to %s" % OUT_DIR)
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SKIRT REFINE COMPARISON RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SKIRT REFINE COMPARISON RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()
	_camera = _add_camera(34.0)
	_camera.current = true

	var girl: Player3D = _make_avatar("girl", "Girl", 0.0)
	add_child(girl)
	await _frames(SETTLE)
	_check(girl.wear_skirt, "Girl wears the skirt through the real profile path")
	var anim: AnimationPlayer = _find_anim(girl)
	if anim == null:
		_fail("girl avatar has no AnimationPlayer - pose checks impossible")
		return
	print("   info clips: %s" % str(anim.get_animation_list()))

	var measurement: Dictionary = MEASURE_SCRIPT.measure(girl)
	if measurement.is_empty():
		_fail("SkirtFitMeasure returned nothing on the production avatar")
		return
	print("   info measured rings: waist %.3f@%+.3f hip %.3f@%+.3f mid %.3f@%+.3f hem %.3f@%+.3f knee %+.3f bone_scale %.2f" % [
		float(measurement["waist_r"]), float(measurement["waist_h"]),
		float(measurement["hip_r"]), float(measurement["hip_h"]),
		float(measurement["mid_r"]), float(measurement["mid_h"]),
		float(measurement["hem_r"]), float(measurement["hem_h"]),
		float(measurement["knee_h"]), float(measurement["bone_scale"]),
	])
	print("   info body profile: %s" % str(measurement.get("profile", "")))
	_last_knee_h = float(measurement["knee_h"])

	var production: Node3D = _find_named(girl, "Skirt") as Node3D
	_check(production != null, "baseline: production GirlSkirt present on the Hips attachment")
	await _capture_set("c3_prod", girl, anim)

	for design: Dictionary in _designs():
		var variant: Node3D = await _install(girl, design)
		if variant == null:
			continue
		print("")
		_report_design(design)
		_check_variant_mesh(design, variant)
		await _frames(4)
		await _capture_set(String(design["label"]), girl, anim)
		_play(anim, ["Idle_A", "Idle", "Idle_B"], 0.4)
		await _frames(3)


## Guards against a builder regression silently rendering no skirt at all.
func _check_variant_mesh(design: Dictionary, variant: Node3D) -> void:
	var instance: MeshInstance3D = null
	if variant.get_child_count() > 0 and variant.get_child(0) is MeshInstance3D:
		instance = variant.get_child(0) as MeshInstance3D
	if instance == null or instance.mesh == null:
		_fail("%s produced no MeshInstance3D" % str(design["label"]))
		return
	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	_check(verts.size() > 0, "%s mesh built (%d verts)" % [str(design["label"]), verts.size()])


# --- candidate designs (fit anchors identical to C3; only pleat treatment differs) ---

func _designs() -> Array:
	return [
		{
			"label": "a_soft_aline",
			"nickname": "A - soft A-line (12 pleats, flat facets, rounded hem)",
			"scale": 45.0,
			"pleats": 12,
			"samples": [Vector2(0.0, 0.0), Vector2(0.5, 1.0)],
			"ellipse_z": 1.0,
			"smooth_normals": false,
			"rings": [
				{"h": 0.110, "peak": 0.1180, "depth": 0.0020, "dip": 0.0},
				{"h": 0.020, "peak": 0.1625, "depth": 0.0040, "dip": 0.0},
				{"h": -0.050, "peak": 0.1970, "depth": 0.0055, "dip": 0.0},
				{"h": -0.095, "peak": 0.2055, "depth": 0.0070, "dip": 0.0},
				{"h": -0.135, "peak": 0.2134, "depth": 0.0085, "dip": 0.0},
				{"h": -0.165, "peak": 0.2200, "depth": 0.0100, "dip": 0.0045},
			],
			"hem": {
				"bulge_drop": 0.0030, "bulge_scale": 1.010,
				"tuck_drop": 0.0058, "tuck_scale": 0.992,
				"hide_drop": 0.0052, "hide_scale": 0.86,
			},
			"band": {
				"height": 0.032, "proud": 0.003, "taper": 0.002,
				"inset": 0.80, "lift": 0.0015, "segments": 32,
			},
			"navy": Color(0.15, 0.21, 0.41),
			"tint_peak": Color(1.0, 1.0, 1.0),
			"tint_valley": Color(0.93, 0.94, 0.96),
			"tint_band": Color(0.90, 0.91, 0.95),
			"tint_cap": Color(0.87, 0.88, 0.92),
			"tint_lip": Color(0.95, 0.96, 0.98),
		},
		{
			"label": "b_knife_pleat",
			"nickname": "B - knife pleats (10 broad panels, flat facets, crisp folds)",
			"scale": 45.0,
			"pleats": 10,
			"samples": [
				Vector2(0.0, 0.0), Vector2(0.30, 0.03), Vector2(0.55, 0.06),
				Vector2(0.72, 0.45), Vector2(0.86, 0.95),
			],
			"ellipse_z": 1.0,
			"smooth_normals": false,
			"rings": [
				{"h": 0.110, "peak": 0.1170, "depth": 0.0015, "dip": 0.0},
				{"h": 0.020, "peak": 0.1635, "depth": 0.0045, "dip": 0.0},
				{"h": -0.050, "peak": 0.1964, "depth": 0.0052, "dip": 0.0},
				{"h": -0.095, "peak": 0.2045, "depth": 0.0065, "dip": 0.0},
				{"h": -0.135, "peak": 0.2114, "depth": 0.0075, "dip": 0.0},
				{"h": -0.165, "peak": 0.2180, "depth": 0.0090, "dip": 0.0035},
			],
			"hem": {
				"bulge_drop": 0.0030, "bulge_scale": 1.010,
				"tuck_drop": 0.0058, "tuck_scale": 0.992,
				"hide_drop": 0.0052, "hide_scale": 0.86,
			},
			"band": {
				"height": 0.030, "proud": 0.003, "taper": 0.002,
				"inset": 0.80, "lift": 0.0015, "segments": 32,
			},
			"navy": Color(0.15, 0.21, 0.41),
			"tint_peak": Color(1.0, 1.0, 1.0),
			"tint_valley": Color(0.965, 0.97, 0.98),
			"tint_band": Color(0.90, 0.91, 0.95),
			"tint_cap": Color(0.87, 0.88, 0.92),
			"tint_lip": Color(0.97, 0.975, 0.985),
		},
		{
			"label": "c_draped_folds",
			"nickname": "C - draped soft folds (10 folds, smooth shading, slight ellipse)",
			"scale": 45.0,
			"pleats": 10,
			"samples": [
				Vector2(0.0, 0.0), Vector2(0.2, 0.346), Vector2(0.4, 0.905),
				Vector2(0.6, 0.905), Vector2(0.8, 0.346),
			],
			"ellipse_z": 0.94,
			"smooth_normals": true,
			"rings": [
				{"h": 0.110, "peak": 0.1170, "depth": 0.0012, "dip": 0.0},
				{"h": 0.040, "peak": 0.1550, "depth": 0.0030, "dip": 0.0},
				{"h": -0.020, "peak": 0.1870, "depth": 0.0045, "dip": 0.0},
				{"h": -0.050, "peak": 0.1950, "depth": 0.0045, "dip": 0.0},
				{"h": -0.095, "peak": 0.2045, "depth": 0.0065, "dip": 0.0},
				{"h": -0.135, "peak": 0.2124, "depth": 0.0080, "dip": 0.0},
				{"h": -0.165, "peak": 0.2205, "depth": 0.0082, "dip": 0.0060},
			],
			"hem": {
				"bulge_drop": 0.0030, "bulge_scale": 1.010,
				"tuck_drop": 0.0058, "tuck_scale": 0.992,
				"hide_drop": 0.0052, "hide_scale": 0.86,
			},
			"band": {
				"height": 0.032, "proud": 0.003, "taper": 0.002,
				"inset": 0.80, "lift": 0.0015, "segments": 32,
			},
			"navy": Color(0.15, 0.21, 0.41),
			"tint_peak": Color(1.0, 1.0, 1.0),
			"tint_valley": Color(0.95, 0.955, 0.97),
			"tint_band": Color(0.90, 0.91, 0.95),
			"tint_cap": Color(0.87, 0.88, 0.92),
			"tint_lip": Color(0.96, 0.965, 0.975),
		},
	]


# --- per-design geometry report and coverage checks ---------------------------------

func _report_design(design: Dictionary) -> void:
	var rings: Array = design["rings"]
	var hem: Dictionary = rings[rings.size() - 1]
	var roll: Dictionary = design["hem"]
	var hem_bottom: float = float(hem["h"]) - float(roll["tuck_drop"]) - float(hem["dip"])
	var peakest: float = 0.0
	var worst_deficit: float = -INF
	var worst_h: float = 0.0
	for ring: Dictionary in rings:
		var peak: float = float(ring["peak"])
		var valley: float = peak - 2.0 * float(ring["depth"])
		var c3: float = _c3_valley_at(float(ring["h"]))
		var deficit: float = c3 - valley
		if deficit > worst_deficit:
			worst_deficit = deficit
			worst_h = float(ring["h"])
		peakest = maxf(peakest, peak)
	print("   info %s" % str(design["nickname"]))
	print("        width %.3f m (front depth %.3f m) | hem bottom %+.4f m | knee %+.3f m" % [
		peakest * 2.0, peakest * 2.0 * float(design["ellipse_z"]), hem_bottom, _last_knee_h,
	])
	_check(
		hem_bottom <= C3_HEM_BOTTOM,
		"%s hem bottom %+.4f m reaches at least as low as C3 (%+.4f)" % [
			str(design["label"]), hem_bottom, C3_HEM_BOTTOM,
		]
	)
	_check(
		hem_bottom <= SHORTS_TUCK_BOTTOM,
		"%s hem bottom %+.4f m stays below the painted navy shorts (%+.4f)" % [
			str(design["label"]), hem_bottom, SHORTS_TUCK_BOTTOM,
		]
	)
	# 1e-6 tolerance: a ring authored exactly on C3's radius must not fail on float noise.
	_check(
		worst_deficit <= 0.000001,
		"%s pleat valleys are never inside C3's surface (worst %+.4f m at h %+.3f)" % [
			str(design["label"]), -worst_deficit, worst_h,
		]
	)
	_check(peakest * 2.0 <= 0.460, "%s max width %.3f m stays within the C3 envelope" % [
		str(design["label"]), peakest * 2.0,
	])


## C3's valley radius at an arbitrary height, linearly interpolated along its ring polyline.
func _c3_valley_at(height: float) -> float:
	for index: int in C3_VALLEYS.size() - 1:
		var upper: Vector2 = C3_VALLEYS[index]
		var lower: Vector2 = C3_VALLEYS[index + 1]
		if height <= upper.x and height >= lower.x:
			var span: float = upper.x - lower.x
			if span <= 0.0:
				return upper.y
			var t: float = (upper.x - height) / span
			return lerpf(upper.y, lower.y, t)
	if height > (C3_VALLEYS[0] as Vector2).x:
		return (C3_VALLEYS[0] as Vector2).y
	return (C3_VALLEYS[C3_VALLEYS.size() - 1] as Vector2).y


# --- skirt installation ------------------------------------------------------------

func _install(girl: Player3D, design: Dictionary) -> Node3D:
	var current: Node3D = _find_named(girl, "Skirt") as Node3D
	if current == null:
		_fail("no Skirt node to replace on the avatar")
		return null
	var attachment: Node = current.get_parent()
	current.get_parent().remove_child(current)
	current.free()
	var variant: Node3D = VARIANT_SCRIPT.new() as Node3D
	variant.name = "Skirt"
	variant.call("configure", design)
	attachment.add_child(variant)
	await get_tree().process_frame
	return variant


# --- capture set -------------------------------------------------------------------

func _capture_set(prefix: String, girl: Player3D, anim: AnimationPlayer) -> void:
	_play(anim, ["Idle_A", "Idle", "Idle_B"], 0.4)
	await _frames(4)
	await _shot(girl, prefix + "_idle_full_front", 0.88, 3.2, "front")
	await _shot(girl, prefix + "_idle_front", 0.55, 1.8, "front")
	await _shot(girl, prefix + "_idle_quarter", 0.55, 1.8, "quarter")
	await _shot(girl, prefix + "_idle_side", 0.55, 1.8, "side")
	await _shot(girl, prefix + "_idle_back", 0.55, 1.8, "back")
	await _shot(girl, prefix + "_idle_hem_front", 0.42, 1.1, "front")
	await _shot(girl, prefix + "_idle_hem_side", 0.42, 1.1, "side")

	_play(anim, ["Walk", "Walking_A", "Walk_A"], 0.25)
	await _frames(3)
	await _shot(girl, prefix + "_walk_front", 0.50, 1.8, "front")
	await _shot(girl, prefix + "_walk_side", 0.50, 1.8, "side")

	_play(anim, ["Running_A", "Run", "Jog", "Walk"], 0.5)
	await _frames(3)
	await _shot(girl, prefix + "_run_front", 0.50, 1.8, "front")
	await _shot(girl, prefix + "_run_quarter", 0.50, 1.8, "quarter")

	_play(anim, ["Jump_Full_Short", "Jump_Full_Long", "Jump_Start", "Jump"], 0.5)
	await _frames(3)
	await _shot(girl, prefix + "_jump_front", 0.55, 1.8, "front")
	await _shot(girl, prefix + "_jump_side", 0.55, 1.8, "side")
	await _shot(girl, prefix + "_jump_hem_front", 0.42, 1.1, "front")
	await _shot(girl, prefix + "_jump_hem_side", 0.42, 1.1, "side")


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


# --- studio / avatars ---------------------------------------------------------------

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


# --- animation helpers ---------------------------------------------------------------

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


# --- generic helpers -----------------------------------------------------------------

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


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
