extends Node3D
## PRODUCTION VERIFICATION (P5) for the fuller + softer skirt (Option C).
##
## Builds the avatars through `VillageWorld.configure_avatar` and the village through the
## real `VillageWorld.tscn`, so the skirt on screen is the PRODUCTION `GirlSkirt`
## instance exactly as a learner gets it. Captures the full P5 shot list on the real
## production Girl plus the village, and reports ring radii, width, height, top/bottom,
## vertex/tri counts and fold angles.
##
## Run windowed:
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/school_skirt_final/P5ProductionVerification.tscn

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/school_skirt_p5_production_verification"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const SETTLE: int = 24
const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24
const GAMEPLAY_OFFSET: Vector3 = Vector3(0.0, 4.6, 6.6)
const GAMEPLAY_FOV: float = 62.0
const EXPECTED_NAVY: Color = Color(0.15, 0.21, 0.41)
const BONE_SCALE: float = 45.0

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null
var _close_cam: Camera3D = null
var _world: VillageWorld = null

func _ready() -> void:
	_save = TestSaveGuard.new("school_skirt_p5_production_verification")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("p5_verify: writing to %s" % OUT_DIR)
	await get_tree().process_frame
	await _run_studio()
	await _run_village()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("P5 PRODUCTION VERIFICATION RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("P5 PRODUCTION VERIFICATION RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)

func _run_studio() -> void:
	_build_studio()
	_close_cam = _add_camera(34.0)
	_close_cam.current = true
	var boy: Player3D = _make_avatar("boy", "Boy", -2.6)
	add_child(boy)
	var girl: Player3D = _make_avatar("girl", "Girl", 0.65)
	add_child(girl)
	await _frames(SETTLE)
	var boy_anim: AnimationPlayer = _find_anim(boy)
	var girl_anim: AnimationPlayer = _find_anim(girl)
	if boy_anim == null or girl_anim == null:
		_fail("at least one avatar has no AnimationPlayer")
		return
	_play_idle(boy_anim); _play_idle(girl_anim)
	await _frames(4)
	var skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	_check(skirt != null, "GIRL wears the production GirlSkirt instance")
	if skirt != null:
		var att: Node = skirt.get_parent()
		_check(att is BoneAttachment3D and (att as BoneAttachment3D).bone_name == "Hips", "skirt attached to Hips BoneAttachment3D")
		_check_skirt_mesh(skirt)
	_report_rings(skirt)
	_report_fold(skirt)
	# Idle
	_play_idle(girl_anim)
	await _frames(4)
	await _capture_close(girl, "girl_idle_front", Vector3(0.0, 0.88, 0.0), 3.2, "front")
	await _capture_close(girl, "girl_idle_quarter", Vector3(0.0, 0.88, 0.0), 3.2, "quarter")
	await _capture_close(girl, "girl_idle_side", Vector3(0.0, 0.88, 0.0), 3.2, "side")
	await _capture_close(girl, "girl_idle_back", Vector3(0.0, 0.88, 0.0), 3.2, "back")
	# Close-ups
	await _capture_close(girl, "cu_front_center", Vector3(0.0, 0.55, 0.0), 0.62, "front", 26.0)
	await _capture_close(girl, "cu_front_left", Vector3(0.0, 0.55, 0.0), 0.62, "front_left", 26.0)
	await _capture_close(girl, "cu_front_right", Vector3(0.0, 0.55, 0.0), 0.62, "front_right", 26.0)
	await _capture_close(girl, "cu_hem", Vector3(0.0, 0.40, 0.0), 0.62, "front", 26.0)
	await _capture_close(girl, "cu_waist_front", Vector3(0.0, 0.66, 0.0), 0.50, "side", 24.0)
	await _capture_close(girl, "cu_waist_quarter", Vector3(0.0, 0.66, 0.0), 0.50, "quarter", 24.0)
	# Walk
	_play_walk(girl_anim)
	await _frames(4)
	await _capture_close(girl, "girl_walk_front", Vector3(0.0, 0.88, 0.0), 3.2, "front")
	await _capture_close(girl, "girl_walk_quarter", Vector3(0.0, 0.88, 0.0), 3.2, "quarter")
	await _capture_close(girl, "girl_walk_side", Vector3(0.0, 0.88, 0.0), 3.2, "side")
	# Run
	_play_run(girl_anim)
	await _frames(4)
	await _capture_close(girl, "girl_run_front", Vector3(0.0, 0.88, 0.0), 3.2, "front")
	await _capture_close(girl, "girl_run_quarter", Vector3(0.0, 0.88, 0.0), 3.2, "quarter")
	await _capture_close(girl, "girl_run_side", Vector3(0.0, 0.88, 0.0), 3.2, "side")
	# Jump
	_play_jump(girl_anim)
	await _frames(4)
	await _capture_close(girl, "girl_jump_front", Vector3(0.0, 0.85, 0.0), 3.2, "front")
	await _capture_close(girl, "girl_jump_side", Vector3(0.0, 0.85, 0.0), 3.2, "side")
	# Boy + girl
	boy.position = Vector3(0.65 - 1.2, 0.0, 0.0)
	_play_idle(boy_anim); _play_idle(girl_anim)
	await _frames(4)
	var centre: Vector3 = Vector3((boy.global_position.x + girl.global_position.x) * 0.5, 0.85, 0.0)
	_close_cam.look_at_from_position(Vector3(centre.x, 0.91, 3.4), centre, Vector3.UP)
	await _write("boy_girl_together")

func _run_village() -> void:
	_close_cam.current = false
	_close_cam.queue_free()
	_close_cam = null
	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")
	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		_fail("cannot load VillageWorld.tscn")
		return
	add_child(_world)
	var _vcam_early: Camera3D = _world.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if _vcam_early != null:
		_vcam_early.current = true
	await _wait_for_world()
	await _frames(28)
	var player: Player3D = _world.get_node_or_null("Player") as Player3D
	var rig: FollowCamera3D = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if player == null or rig == null:
		_fail("village is missing Player or CameraRig")
		return
	_set_hud_visible(false)
	_check(player.wear_skirt == true, "spawned village Girl has wear_skirt=true")
	_check(rig.offset.distance_to(GAMEPLAY_OFFSET) < 0.001, "production camera rig at shipped offset")
	var village_skirt: Node3D = _find_named(player, "Skirt") as Node3D
	_check(village_skirt != null, "spawned village Girl wears production GirlSkirt")
	var vcam: Camera3D = _world.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if vcam != null:
		vcam.current = true
	await _frames(6)
	await _write("gameplay_distance_front")
	rig.orbit_yaw = deg_to_rad(40.0)
	await _frames(4)
	await _write("gameplay_distance_quarter")
	rig.orbit_yaw = PI
	await _frames(4)
	await _write("gameplay_distance_back")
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

func _capture_close(subject: Node3D, shot_name: String, focus: Vector3, distance: float, view: String = "front", fov: float = 34.0) -> void:
	_close_cam.fov = fov
	var centre: Vector3 = subject.global_position + focus
	var camera_pos: Vector3
	match view:
		"quarter":
			camera_pos = Vector3(centre.x + distance * 0.7, centre.y + 0.06, centre.z + distance * 0.7)
		"side":
			camera_pos = Vector3(centre.x + distance, centre.y + 0.06, centre.z)
		"back":
			camera_pos = Vector3(centre.x, centre.y + 0.06, centre.z - distance)
		"front_left":
			camera_pos = Vector3(centre.x - distance * 0.4, centre.y + 0.06, centre.z + distance * 0.85)
		"front_right":
			camera_pos = Vector3(centre.x + distance * 0.4, centre.y + 0.06, centre.z + distance * 0.85)
		_:
			camera_pos = Vector3(centre.x, centre.y + 0.06, centre.z + distance)
	_close_cam.look_at_from_position(camera_pos, centre, Vector3.UP)
	await _write(shot_name)

func _check_skirt_mesh(skirt: Node3D) -> void:
	var mi: MeshInstance3D = null
	if skirt.get_child_count() > 0 and skirt.get_child(0) is MeshInstance3D:
		mi = skirt.get_child(0) as MeshInstance3D
	if mi == null or mi.mesh == null:
		_fail("integrated skirt has no MeshInstance3D child with a mesh")
		return
	var material: StandardMaterial3D = mi.material_override as StandardMaterial3D
	if material == null:
		_fail("integrated skirt has no StandardMaterial3D override")
		return
	_check(material.albedo_color.is_equal_approx(EXPECTED_NAVY), "skirt albedo is the approved navy %s" % str(material.albedo_color))
	_check(material.roughness > 0.85, "skirt material is matte (roughness %.2f)" % material.roughness)
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if verts.is_empty():
		_fail("integrated skirt mesh has no vertices")
		return
	_check(verts.size() >= 192, "skirt mesh carries the full v2 geometry (%d verts)" % verts.size())
	print("   info skirt mesh: %d verts, %d tris" % [verts.size(), (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3])
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	for v: Vector3 in verts:
		var w: Vector3 = mi.global_transform * v
		lo = Vector3(minf(lo.x, w.x), minf(lo.y, w.y), minf(lo.z, w.z))
		hi = Vector3(maxf(hi.x, w.x), maxf(hi.y, w.y), maxf(hi.z, w.z))
	var size: Vector3 = hi - lo
	print("   info skirt world AABB size=(x=%.3f y=%.3f z=%.3f) top_y=%.3f bottom_y=%.3f" % [size.x, size.y, size.z, hi.y, lo.y])
	_check(size.y >= 0.15 and size.y <= 0.35, "skirt height %.3f m is mid-thigh school-skirt scale" % size.y)
	_check(size.x <= 0.60, "skirt width %.3f m is not an oversized cone" % size.x)

func _report_rings(skirt: Node3D) -> void:
	var mi: MeshInstance3D = skirt.get_child(0) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var highest: float = -10.0
	var lowest: float = 10.0
	var widest: float = 0.0
	for v: Vector3 in verts:
		var r: float = sqrt(v.x * v.x + v.z * v.z) * BONE_SCALE
		widest = maxf(widest, r)
		highest = maxf(highest, v.y * BONE_SCALE)
		lowest = minf(lowest, v.y * BONE_SCALE)
	print("   info mesh: %d verts, %d tris, height %.4f m, top %+.4f, bottom %+.4f" % [verts.size(), (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, highest - lowest, highest, lowest])
	print("   info width: %.4f m overall (2 x %.4f peak radius incl. hem lip)" % [widest * 2.0, widest])
	print("   info ring radii (peak/valley) at the six approved anchor heights:")
	var heights: Array = [0.110, 0.020, -0.050, -0.095, -0.135, -0.165]
	for h: float in heights:
		var best_key: int = 999999
		var radii: Dictionary = {}
		for v: Vector3 in verts:
			var key: int = int(round(v.y * BONE_SCALE * 1000.0))
			if absf(float(key) / 1000.0 - h) > 0.004:
				continue
			var r: float = sqrt(v.x * v.x + v.z * v.z) * BONE_SCALE
			if absf(v.y * BONE_SCALE - h) < absf(float(best_key) / 1000.0 - h) - 0.0005:
				best_key = key
				radii = {}
			if key == best_key:
				radii[snappedf(r, 0.00005)] = true
		if radii.is_empty():
			print("     h %+.3f: no row" % h)
			continue
		var sorted: Array = radii.keys()
		sorted.sort()
		print("     h %+.3f: peak %.4f  valley %.4f  (ratio to P4 %.4f)" % [h, float(sorted[sorted.size() - 1]), float(sorted[0]), float(sorted[sorted.size() - 1]) / (0.1170 if h > 0.1 else 0.2180)])

func _report_fold(skirt: Node3D) -> void:
	var mi: MeshInstance3D = skirt.get_child(0) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var quads: int = verts.size() / 4
	var bands: Dictionary = {}
	for q: int in quads:
		var c: Vector3 = (verts[q * 4] + verts[q * 4 + 1] + verts[q * 4 + 2] + verts[q * 4 + 3]) * 0.25
		var key: int = int(round(c.y * BONE_SCALE * 1000.0))
		if not bands.has(key):
			bands[key] = []
		(bands[key] as Array).append(q)
	var worst: float = 0.0
	var worst_h: float = 0.0
	var total: float = 0.0
	var samples: int = 0
	var sharp: int = 0
	var keys: Array = bands.keys()
	keys.sort()
	for key: int in keys:
		var height: float = float(key) / 1000.0
		if height > 0.135 or height < -0.160:
			continue
		var turns: Array = _turns(bands[key], verts, norms)
		for t: float in turns:
			total += t
			samples += 1
			if t > 30.0:
				sharp += 1
			if t > worst:
				worst = t
				worst_h = height
	print("   info fold angles (body rows only): worst %.1f deg (h %+.3f), mean %.1f deg, facets > 30 deg: %d" % [worst, worst_h, total / maxf(1.0, float(samples)), sharp])

func _turns(quads: Array, vertices: PackedVector3Array, normals: PackedVector3Array) -> Array:
	var ordered: Array = quads.duplicate()
	ordered.sort_custom(func(a: int, b: int) -> bool:
		return atan2(_centre(vertices, a).x, _centre(vertices, a).z) < atan2(_centre(vertices, b).x, _centre(vertices, b).z))
	var turns: Array = []
	for i: int in ordered.size():
		var cur: int = int(ordered[i])
		var nxt: int = int(ordered[(i + 1) % ordered.size()])
		turns.append(rad_to_deg((normals[cur * 4] as Vector3).angle_to(normals[nxt * 4])))
	return turns

func _centre(vertices: PackedVector3Array, quad: int) -> Vector3:
	return (vertices[quad * 4] + vertices[quad * 4 + 1] + vertices[quad * 4 + 2] + vertices[quad * 4 + 3]) * 0.25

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

func _play_idle(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Idle_A", "Idle", "Idle_B", "Idle_No"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(0.4, true)

func _play_walk(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Walk", "Walking_A", "Walk_A"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(player.get_animation(clip).length * 0.5, true)

func _play_run(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Root|Run", "Running_A", "Run"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(player.get_animation(clip).length * 0.5, true)

func _play_jump(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Root|Jump", "Jump_Full_Short", "Jump_Full_Long", "Jump"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(player.get_animation(clip).length * 0.4, true)

func _pick_clip(player: AnimationPlayer, options: Array) -> String:
	if player == null:
		return ""
	for clip: String in options:
		if player.has_animation(clip):
			return clip
	var all: PackedStringArray = player.get_animation_list()
	for want: String in options:
		for existing: String in all:
			if existing.contains(want):
				return existing
	return ""

func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > WORLD_READY_SPREAD:
			print("p5_verify: world on screen after %d frames." % frames)
			return
	_fail("village never rendered within %d frames" % WORLD_READY_MAX_FRAMES)

func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame

func _set_hud_visible(shown: bool) -> void:
	if _world == null:
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown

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