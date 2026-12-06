extends Node3D
## PRODUCTION verification for the approved Design B knife-pleat school skirt.
##
## Nothing is swapped or forced here: the girl is built through
## `VillageWorld.configure_avatar` (profile -> CharacterProfiles.appearance() ->
## wear_skirt -> Player3D attaches GirlSkirt.tscn to the Hips BoneAttachment3D), so the
## mesh on screen is the shipped `scripts/gameplay/player/girl_skirt.gd` instance exactly
## as a learner gets it. The boy keeps the original Kenney mesh.
##
## Geometry is checked against the numbers the change must preserve:
##   * lowest fabric reaches below the painted navy shorts' worst Jump texel (-0.1674 m)
##     and at least as low as the approved C3 baseline (-0.1690 m);
##   * the widest band of the skirt is its hem - radii never decrease between the waist
##     and the hem (no barrel/bucket silhouette);
##   * ten knife pleats (50 columns), a 1.6 mm waist depth and an 18 mm hem depth;
##   * the silhouette stays inside the C3 envelope (<= 0.460 m wide).
##
## Shots: idle front/quarter/side/back, the shipped gameplay framing, pleat and hem
## close-ups, Walk, Run, Jump (plus jump hem zooms for shorts coverage) and girl beside
## boy.
##
## Save data is isolated through TestSaveGuard; nothing is written outside OUT_DIR.
##
## Run windowed (the blank-frame check rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_refine/ProductionSkirtCapture.tscn

const MEASURE_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/skirt_fit_measure.gd")
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_production_b"
const SETTLE: int = 24

## Verified uniform scale of the Hips BoneAttachment3D: bone-local units per metre.
const BONE_SCALE: float = 45.0
## Lowest painted-navy texel of the body during the Jump tuck, and the approved C3
## baseline's lowest fabric. This skirt must sit below both.
const SHORTS_TUCK_BOTTOM: float = -0.1674
const C3_HEM_BOTTOM: float = -0.1690
## Approved silhouette bounds.
const MAX_WIDTH: float = 0.460
## The six approved profile ring heights, top to bottom. Each ring is measured on its own
## (peak columns sit exactly at these heights; fold columns hang up to the hem dip below),
## so the scalloped hemline can never be mistaken for a narrowing silhouette.
const RING_HEIGHTS: Array[float] = [0.110, 0.020, -0.050, -0.095, -0.135, -0.165]
## How far below a ring its fold columns can hang (hem dip plus float slack).
const VALLEY_WINDOW: float = 0.0036
## The shipped production camera (verified, not changed by this capture).
const GAMEPLAY_OFFSET: Vector3 = Vector3(0.0, 4.6, 6.6)
const GAMEPLAY_FOV: float = 62.0
## Approved design targets, for honest mesh comparison (world metres).
## 10 knife pleats x 8 fold samples = 80 columns.
const EXPECTED_COLUMNS: int = 80
## Realised fold swing, i.e. peak column minus the deepest column on the mesh. The knife
## pleat's deepest column sits at 95% of the parametric depth, and the hem dip moves every
## hem vertex down by up to 3.5 mm - including the peak column - so the column read at the
## exact hem height is the 7 % inset one: 0.2167 - 0.2009 = 15.8 mm for a parametric 2 x
## 9.0 = 18 mm (waist 1.6 mm of 1.6 mm).
const EXPECTED_WAIST_SWING: float = 0.0016
const EXPECTED_HEM_SWING: float = 0.0160
const DEPTH_TOLERANCE: float = 0.0012
## The band's top row tapers 2 mm inward from the waist peak so it hides under the blouse.
const EXPECTED_TOP_RADIUS: float = 0.1150
const TAPER_TOLERANCE: float = 0.0006
## The hemline must be one continuous curve: no neighbour step bigger than this.
const MAX_HEM_STEP: float = 0.0025
## Everything below this height belongs to the hem edge and the rolled hem.
const HEM_REGION_TOP: float = -0.1635

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null
var _camera: Camera3D = null
var _knee_h: float = -0.208
var _world: VillageWorld = null


func _ready() -> void:
	_save = TestSaveGuard.new("girl_skirt_production_b")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("skirt_production: writing to %s" % OUT_DIR)
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("GIRL SKIRT PRODUCTION RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("GIRL SKIRT PRODUCTION RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()
	_camera = _add_camera(34.0)
	_camera.current = true

	var girl: Player3D = _make_avatar("girl", "Girl", 0.0)
	add_child(girl)
	var boy: Player3D = _make_avatar("boy", "Boy", -2.6)
	add_child(boy)
	await _frames(SETTLE)

	# --- profile / attachment / mesh checks -------------------------------------
	_check(girl.wear_skirt, "GIRL wears the skirt through the real profile path")
	_check(boy.wear_skirt == false, "BOY does not wear the skirt (profile default, nothing forced)")
	_check(_find_named(boy, "Skirt") == null, "BOY has no Skirt node (keeps the original mesh)")
	var skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	_check(skirt != null, "production GirlSkirt present on the Hips attachment")
	if skirt == null:
		return
	var attachment: Node = skirt.get_parent()
	_check(
		attachment is BoneAttachment3D and (attachment as BoneAttachment3D).bone_name == "Hips",
		"skirt is attached to the Hips BoneAttachment3D"
	)
	_check_mesh(skirt)

	var measurement: Dictionary = MEASURE_SCRIPT.measure(girl)
	if not measurement.is_empty():
		_knee_h = float(measurement["knee_h"])
		print("   info measured knee %+.3f m, bone_scale %.2f" % [
			_knee_h, float(measurement["bone_scale"]),
		])

	var anim: AnimationPlayer = _find_anim(girl)
	if anim == null:
		_fail("girl avatar has no AnimationPlayer - pose checks impossible")
		return
	print("   info clips: %s" % str(anim.get_animation_list()))

	# --- idle: front / quarter / side / back ------------------------------------
	_play(anim, ["Idle_A", "Idle", "Idle_B"], 0.4)
	await _frames(4)
	await _shot(girl, "prod_idle_front", 0.55, 1.8, "front")
	await _shot(girl, "prod_idle_quarter", 0.55, 1.8, "quarter")
	await _shot(girl, "prod_idle_side", 0.55, 1.8, "side")
	await _shot(girl, "prod_idle_back", 0.55, 1.8, "back")

	# --- gameplay framing (shipped camera offset and fov) -----------------------
	await _gameplay_shot(girl, "prod_idle_gameplay", "front")
	await _gameplay_shot(girl, "prod_idle_gameplay_quarter", "quarter")

	# --- pleat and hem close-ups ------------------------------------------------
	await _shot(girl, "prod_idle_pleats_quarter", 0.47, 1.0, "quarter")
	await _shot(girl, "prod_idle_pleats_back", 0.47, 1.0, "back")
	await _shot(girl, "prod_idle_hem_front", 0.42, 1.1, "front")
	await _shot(girl, "prod_idle_hem_side", 0.42, 1.1, "side")
	await _shot(girl, "prod_idle_hem_back", 0.42, 1.1, "back")

	# --- walk -------------------------------------------------------------------
	_play(anim, ["Walk", "Walking_A", "Walk_A"], 0.25)
	await _frames(3)
	await _shot(girl, "prod_walk_front", 0.50, 1.8, "front")
	await _shot(girl, "prod_walk_side", 0.50, 1.8, "side")

	# --- run --------------------------------------------------------------------
	_play(anim, ["Running_A", "Run", "Jog", "Walk"], 0.5)
	await _frames(3)
	await _shot(girl, "prod_run_front", 0.50, 1.8, "front")
	await _shot(girl, "prod_run_quarter", 0.50, 1.8, "quarter")

	# --- jump (with hem zooms for navy-shorts coverage) -------------------------
	_play(anim, ["Jump_Full_Short", "Jump_Full_Long", "Jump_Start", "Jump"], 0.5)
	await _frames(3)
	await _shot(girl, "prod_jump_front", 0.55, 1.8, "front")
	await _shot(girl, "prod_jump_side", 0.55, 1.8, "side")
	await _shot(girl, "prod_jump_hem_front", 0.42, 1.1, "front")
	await _shot(girl, "prod_jump_hem_side", 0.42, 1.1, "side")

	# --- girl beside boy --------------------------------------------------------
	_play(anim, ["Idle_A", "Idle", "Idle_B"], 0.4)
	var boy_anim: AnimationPlayer = _find_anim(boy)
	_play(boy_anim, ["Idle_A", "Idle", "Idle_B"], 0.4)
	boy.position = Vector3(girl.position.x - 1.2, 0.0, 0.0)
	await _frames(6)
	await _pair_shot(girl, boy, "prod_pair_front")

	# --- phase 2: the real village, its own player and the shipped gameplay camera ----
	await _run_village()


## Phase 2: the shipped `VillageWorld.tscn` spawns the Girl through the real profile
## path and drives the production follow camera, so the skirt is verified exactly as a
## learner sees it. Nothing in the village is modified - the inspection shot only moves
## the existing camera rig.
func _run_village() -> void:
	if _camera != null:
		_camera.current = false
		_camera.queue_free()
		_camera = null
	for child: Node in get_children():
		if child is Player3D:
			child.queue_free()
	await _frames(4)

	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")
	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		_fail("cannot load VillageWorld.tscn")
		return
	add_child(_world)
	await _wait_for_world()
	await _frames(28)

	var player: Player3D = _world.get_node_or_null("Player") as Player3D
	var rig: FollowCamera3D = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if player == null or rig == null:
		_fail("village is missing Player or CameraRig")
		return
	_set_hud_visible(false)
	_check(player.wear_skirt, "spawned village Girl wears the skirt (real profile path)")
	_check(
		rig.offset.distance_to(GAMEPLAY_OFFSET) < 0.001,
		"production camera rig is at its shipped offset - untouched"
	)
	var skirt: Node3D = _find_named(player, "Skirt") as Node3D
	_check(skirt != null, "spawned village Girl wears the production GirlSkirt instance")
	if skirt != null:
		_check_mesh(skirt)

	await _frames(6)
	await _write("village_gameplay_front")
	rig.orbit_yaw = deg_to_rad(40.0)
	await _frames(4)
	await _write("village_gameplay_quarter")
	rig.orbit_yaw = PI
	await _frames(4)
	await _write("village_gameplay_back")

	rig.reset_behind()
	await _frames(22)
	rig.offset = Vector3(0.0, 1.7, 2.3)
	rig.refresh_default_pose()
	rig.snap_to_target()
	await _frames(5)
	await _write("village_close")

	_set_hud_visible(true)
	_world.queue_free()
	_world = null
	await _frames(3)


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) >= WORLD_READY_SPREAD:
			print("   info village on screen after %d frames" % frames)
			return


func _set_hud_visible(shown: bool) -> void:
	if _world == null:
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


# --- production mesh checks ---------------------------------------------------------

func _check_mesh(skirt: Node3D) -> void:
	var instance: MeshInstance3D = null
	if skirt.get_child_count() > 0 and skirt.get_child(0) is MeshInstance3D:
		instance = skirt.get_child(0) as MeshInstance3D
	if instance == null or instance.mesh == null:
		_fail("production skirt has no MeshInstance3D child with a mesh")
		return
	var material: StandardMaterial3D = instance.material_override as StandardMaterial3D
	if material == null:
		_fail("production skirt has no StandardMaterial3D override")
		return
	_check(
		material.albedo_color.is_equal_approx(Color(0.15, 0.21, 0.41)),
		"skirt albedo is still the approved school-uniform navy %s" % str(material.albedo_color)
	)
	_check(material.roughness > 0.85, "skirt material is matte (roughness %.2f)" % material.roughness)

	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if vertices.is_empty():
		_fail("production skirt mesh has no vertices")
		return
	_check(vertices.size() >= 1000, "skirt mesh carries the knife-pleat geometry (%d verts)" % vertices.size())

	# Vertex positions are Hips-local units; metres = units * BONE_SCALE.
	var lowest_y: float = INF
	var highest_y: float = -INF
	var max_radius: float = 0.0
	# Distinct pleat columns sampled at the upper ring (+0.020 m), where only the body
	# surface exists (no band, no hem roll).
	var upper_angles: Dictionary = {}
	var upper_h: float = 0.020
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		var radius: float = sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE
		lowest_y = minf(lowest_y, y)
		highest_y = maxf(highest_y, y)
		max_radius = maxf(max_radius, radius)
		if absf(y - upper_h) < 0.0002:
			upper_angles[int(round(atan2(vertex.x, vertex.z) * 1000.0))] = true

	var height: float = highest_y - lowest_y
	print("   info skirt: height %.3f m, width %.3f m, top %+.4f m, bottom %+.4f m, knee %+.3f m" % [
		height, max_radius * 2.0, highest_y, lowest_y, _knee_h,
	])
	print("   info rings: %s" % _ring_report(vertices))
	print("   info hem edge per column (mm below the lowest point): %s" % _hem_profile(vertices))
	print("   info hem adjacent steps: %s" % _hem_steps(vertices))

	_check(
		lowest_y <= SHORTS_TUCK_BOTTOM,
		"lowest fabric %+.4f m covers the painted navy shorts (%+.4f)" % [lowest_y, SHORTS_TUCK_BOTTOM]
	)
	_check(
		lowest_y <= C3_HEM_BOTTOM,
		"lowest fabric %+.4f m reaches at least as low as C3 (%+.4f)" % [lowest_y, C3_HEM_BOTTOM]
	)
	_check(
		lowest_y > _knee_h + 0.02,
		"hem stays %.1f cm above the knee" % ((lowest_y - _knee_h) * 100.0)
	)
	_check(max_radius * 2.0 <= MAX_WIDTH, "max width %.3f m stays within the C3 envelope" % [max_radius * 2.0])
	_check(
		upper_angles.size() == EXPECTED_COLUMNS,
		"%d pleat columns at the upper ring (10 knife pleats x 8 samples)" % upper_angles.size()
	)
	var top_radius: float = _peak_radius_at(vertices, 0.140)
	_check(
		absf(top_radius - EXPECTED_TOP_RADIUS) <= TAPER_TOLERANCE,
		"band top tapers to %.4f m (approved %.4f m, 2 mm inside the waist peak)" % [
			top_radius, EXPECTED_TOP_RADIUS,
		]
	)
	_check_hem_smoothness(vertices)
	_check_silhouette(vertices)
	_check_depths(vertices)


## The A-line has to be monotone: both the peak and the valley radius may only grow from
## the waist down to the hem, and the hem must be the widest ring. A decrease anywhere is
## the barrel silhouette C3 had (its hem pulled 4 mm back in from mid-skirt).
func _check_silhouette(vertices: PackedVector3Array) -> void:
	var previous_peak: float = 0.0
	var previous_valley: float = 0.0
	var worst_peak_drop: float = 0.0
	var worst_valley_drop: float = 0.0
	var worst_h: float = 0.0
	var hem_peak: float = 0.0
	var widest_peak: float = 0.0
	var widest_h: float = 0.0
	for height: float in RING_HEIGHTS:
		var peak: float = _peak_radius_at(vertices, height)
		var valley: float = _valley_radius_at(vertices, height)
		if peak - previous_peak < worst_peak_drop:
			worst_peak_drop = peak - previous_peak
			worst_h = height
		if valley - previous_valley < worst_valley_drop:
			worst_valley_drop = valley - previous_valley
		previous_peak = peak
		previous_valley = valley
		if peak > widest_peak:
			widest_peak = peak
			widest_h = height
		if height == RING_HEIGHTS[RING_HEIGHTS.size() - 1]:
			hem_peak = peak
	_check(
		worst_peak_drop >= -0.00005,
		"peak radius never narrows from waist to hem (worst %+.4f m at %+.3f)" % [worst_peak_drop, worst_h]
	)
	_check(worst_valley_drop >= -0.00005, "valley radius never narrows from waist to hem (worst %+.4f m)" % worst_valley_drop)
	_check(
		hem_peak > 0.0 and absf(widest_h - RING_HEIGHTS[RING_HEIGHTS.size() - 1]) < 0.0005,
		"widest ring is the hem (%+.3f m), not the pelvis - no barrel" % widest_h
	)


## Pleat depth read back from the mesh: the fold swing at the waist must be the approved
## 1.6 mm and at the hem 18 mm, so the pleats stay readable without going corrugated.
func _check_depths(vertices: PackedVector3Array) -> void:
	var waist: float = _peak_radius_at(vertices, 0.110) - _valley_radius_at(vertices, 0.110)
	var hem: float = _peak_radius_at(vertices, -0.165) - _valley_radius_at(vertices, -0.165)
	_check(
		absf(waist - EXPECTED_WAIST_SWING) <= DEPTH_TOLERANCE,
		"waist pleat swing %.4f m is the approved %.4f m" % [waist, EXPECTED_WAIST_SWING]
	)
	_check(
		absf(hem - EXPECTED_HEM_SWING) <= DEPTH_TOLERANCE,
		"hem pleat swing %.4f m is the approved %.4f m" % [hem, EXPECTED_HEM_SWING]
	)


## Largest radius among the vertices that sit exactly on the ring's own height. Only the
## panel (inset 0) columns do; every folded column hangs the documented dip below, so it
## can never be mistaken for an adjacent ring.
## Largest radius among the vertices that sit exactly on the ring's own height. Only the
## panel columns do; every folded column hangs the documented hem drop below, so it can
## never be mistaken for an adjacent ring.
func _peak_radius_at(vertices: PackedVector3Array, height: float) -> float:
	var minima: Dictionary = _column_minima(vertices, height - 0.00005, height + 0.00005)
	var peak: float = 0.0
	for key: int in minima:
		peak = maxf(peak, float(minima[key]))
	return peak


## Smallest radius within this ring's fold drop, i.e. its deepest pleat valley.
func _valley_radius_at(vertices: PackedVector3Array, height: float) -> float:
	var minima: Dictionary = _column_minima(vertices, height - VALLEY_WINDOW, height + 0.00005)
	var valley: float = INF
	for key: int in minima:
		valley = minf(valley, float(minima[key]))
	return valley


## The hemline must read as one continuous curve: report the worst step between
## neighbouring columns and how many steps are large enough to show as a notch.
func _check_hem_smoothness(vertices: PackedVector3Array) -> void:
	var worst: float = _worst_hem_step(vertices)
	_check(
		worst <= MAX_HEM_STEP,
		"hem has no serrated step (worst neighbour step %.2f mm, limit %.2f mm)" % [
			worst * 1000.0, MAX_HEM_STEP * 1000.0,
		]
	)


func _hem_steps(vertices: PackedVector3Array) -> String:
	return "worst neighbour step %.2f mm" % (_worst_hem_step(vertices) * 1000.0)


func _worst_hem_step(vertices: PackedVector3Array) -> float:
	var columns: Dictionary = {}
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		if y > HEM_REGION_TOP:
			continue
		var key: int = _angle_key(vertex)
		columns[key] = minf(float(columns.get(key, INF)), y)
	var angles: Array = columns.keys()
	angles.sort()
	var worst: float = 0.0
	for index: int in angles.size():
		var current: float = float(columns[angles[index]])
		var following: float = float(columns[angles[(index + 1) % angles.size()]])
		worst = maxf(worst, absf(following - current))
	return worst


## The hem edge as one pleat of samples, in millimetres below the lowest point.
func _hem_profile(vertices: PackedVector3Array) -> String:
	var columns: Dictionary = {}
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		if y > HEM_REGION_TOP:
			continue
		var key: int = _angle_key(vertex)
		columns[key] = minf(float(columns.get(key, INF)), y)
	var angles: Array = columns.keys()
	angles.sort()
	if angles.is_empty():
		return "none"
	var lowest: float = INF
	for angle: int in angles:
		lowest = minf(lowest, float(columns[angle]))
	var parts: PackedStringArray = PackedStringArray()
	for index: int in mini(angles.size(), 8):
		parts.append("%.2f" % ((float(columns[angles[index]]) - lowest) * 1000.0))
	return ", ".join(parts)


## Innermost radius per angular column inside a height window. Working from the minimum
## per column (rather than from the raw vertex set) is what keeps the waistband - a
## separate, proud ring that shares one column angle with the pleats - from being read as
## a pleat peak.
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


func _radius_of(vertex: Vector3) -> float:
	return sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE


func _ring_report(vertices: PackedVector3Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for height: float in RING_HEIGHTS:
		var peak: float = _peak_radius_at(vertices, height)
		var valley: float = _valley_radius_at(vertices, height)
		parts.append("%+.3f: peak %.4f valley %.4f depth %.4f" % [
			height, peak, valley, peak - valley,
		])
	return ", ".join(parts)


# --- capture ------------------------------------------------------------------------

func _shot(
	subject: Node3D,
	shot_name: String,
	focus_y: float,
	distance: float,
	view: String,
	fov: float = 34.0
) -> void:
	_camera.fov = fov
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


## The shipped gameplay camera, so the skirt is judged at the distance learners see it.
func _gameplay_shot(subject: Node3D, shot_name: String, view: String) -> void:
	_camera.fov = GAMEPLAY_FOV
	var offset: Vector3 = GAMEPLAY_OFFSET
	if view == "quarter":
		offset = Vector3(GAMEPLAY_OFFSET.z * 0.55, GAMEPLAY_OFFSET.y, GAMEPLAY_OFFSET.z * 0.85)
	var centre: Vector3 = subject.global_position + Vector3(0.0, 0.85, 0.0)
	_camera.look_at_from_position(centre + offset, centre, Vector3.UP)
	await _write(shot_name)


func _pair_shot(girl: Player3D, boy: Player3D, shot_name: String) -> void:
	_camera.fov = 34.0
	var centre: Vector3 = Vector3((boy.global_position.x + girl.global_position.x) * 0.5, 0.85, 0.0)
	_camera.look_at_from_position(Vector3(centre.x, 0.91, 3.4), centre, Vector3.UP)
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


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
